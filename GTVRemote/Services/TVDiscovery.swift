import Foundation
import SwiftUI

/// Finds devices advertising the Android TV Remote Service v2 over Bonjour.
final class TVDiscovery: NSObject, ObservableObject {
    static let serviceType = "_androidtvremote2._tcp."

    @Published private(set) var devices: [TVDevice] = []
    @Published private(set) var isSearching = false
    @Published private(set) var lastError: String?

    private let browser = NetServiceBrowser()
    private var pendingServices: [String: NetService] = [:]
    private var searchTimeout: Timer?

    func start() {
        guard !isSearching else { return }
        isSearching = true
        lastError = nil
        browser.delegate = self
        browser.searchForServices(ofType: Self.serviceType, inDomain: "local.")

        searchTimeout?.invalidate()
        searchTimeout = Timer.scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in
            self?.stop()
        }
    }

    func refresh() {
        devices = []
        pendingServices.values.forEach { $0.stop() }
        pendingServices.removeAll()
        stop()
        start()
    }

    func stop() {
        searchTimeout?.invalidate()
        searchTimeout = nil
        browser.stop()
        isSearching = false
    }

    private static func ipAddress(from address: Data) -> String? {
        address.withUnsafeBytes { rawBuffer -> String? in
            guard let base = rawBuffer.baseAddress else { return nil }
            let socketAddress = base.assumingMemoryBound(to: sockaddr.self)
            var hostBuffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))

            switch Int32(socketAddress.pointee.sa_family) {
            case AF_INET:
                var addressIn = socketAddress.assumingMemoryBound(to: sockaddr_in.self).pointee.sin_addr
                let result = withUnsafePointer(to: &addressIn) {
                    inet_ntop(AF_INET, $0, &hostBuffer, socklen_t(hostBuffer.count))
                }
                return result == nil ? nil : String(cString: hostBuffer)

            case AF_INET6:
                var addressIn6 = socketAddress.assumingMemoryBound(to: sockaddr_in6.self).pointee.sin6_addr
                let result = withUnsafePointer(to: &addressIn6) {
                    inet_ntop(AF_INET6, $0, &hostBuffer, socklen_t(hostBuffer.count))
                }
                return result == nil ? nil : String(cString: hostBuffer)

            default:
                return nil
            }
        }
    }
}

extension TVDiscovery: NetServiceBrowserDelegate {
    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        guard pendingServices[service.name] == nil else { return }
        pendingServices[service.name] = service
        service.delegate = self
        service.resolve(withTimeout: 5)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        DispatchQueue.main.async {
            self.devices.removeAll { $0.id == service.name }
        }
    }

    func netServiceBrowserWillSearch(_ browser: NetServiceBrowser) {
        DispatchQueue.main.async { self.isSearching = true }
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        DispatchQueue.main.async {
            self.isSearching = false
            self.lastError = "Network discovery failed. Enter the TV's IP address manually."
        }
    }
}

extension TVDiscovery: NetServiceDelegate {
    func netServiceDidResolveAddress(_ sender: NetService) {
        guard let host = sender.addresses?.compactMap(Self.ipAddress(from:)).first else { return }
        let device = TVDevice(id: sender.name, name: sender.name, host: host)
        DispatchQueue.main.async {
            if !self.devices.contains(device) {
                self.devices.append(device)
            }
        }
        sender.stop()
        pendingServices.removeValue(forKey: sender.name)
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        pendingServices.removeValue(forKey: sender.name)
    }
}
