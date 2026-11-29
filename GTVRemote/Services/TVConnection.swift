import Foundation
import SwiftUI
import AndroidTVRemoteControl

enum RemoteConnectionState: Equatable {
    case idle
    case connecting
    case waitingForCode
    case connected(host: String, app: String?)
    case failed(String)
}

private enum CertificateError: Error {
    case missing
}

/// Owns the pairing and control sessions. All library callbacks arrive on
/// background queues, so published state is always updated on the main queue.
final class TVConnection: ObservableObject {
    @Published private(set) var state: RemoteConnectionState = .idle
    @Published var codeInput: String = ""

    private let pairingManager: PairingManager
    private let remoteManager: RemoteManager
    private let queue = DispatchQueue(label: "gtvremote.connection")
    private let defaults = UserDefaults.standard
    private let savedHostKey = "gtvremote.lastHost"

    private var host: String?
    private var pairingWasSuccessful = false

    var isConnected: Bool {
        if case .connected = state { return true }
        return false
    }

    var canPair: Bool { host != nil }

    init() {
        let cryptoManager = CryptoManager()
        cryptoManager.clientPublicCertificate = {
            guard let url = Bundle.main.url(forResource: "cert", withExtension: "der") else {
                return .Error(.loadCertFromURLError(CertificateError.missing))
            }
            return CertManager().getSecKey(url)
        }

        let tlsManager = TLSManager {
            guard let url = Bundle.main.url(forResource: "cert", withExtension: "p12") else {
                return .Error(.loadCertFromURLError(CertificateError.missing))
            }
            return CertManager().cert(url, "")
        }

        tlsManager.secTrustClosure = { secTrust in
            cryptoManager.serverPublicCertificate = {
                if #available(iOS 14.0, *) {
                    guard let key = SecTrustCopyKey(secTrust) else {
                        return .Error(.secTrustCopyKeyError)
                    }
                    return .Result(key)
                } else {
                    guard let key = SecTrustCopyPublicKey(secTrust) else {
                        return .Error(.secTrustCopyKeyError)
                    }
                    return .Result(key)
                }
            }
        }

        pairingManager = PairingManager(tlsManager, cryptoManager, DefaultLogger())
        remoteManager = RemoteManager(
            tlsManager,
            CommandNetwork.DeviceInfo("GTV Remote", "Apple", "1.0", "GTVRemote", "1"),
            DefaultLogger()
        )

        pairingManager.stateChanged = { [weak self] state in
            DispatchQueue.main.async { self?.handlePairingState(state) }
        }
        remoteManager.stateChanged = { [weak self] state in
            DispatchQueue.main.async { self?.handleRemoteState(state) }
        }
    }

    // MARK: - Connection

    func connect(to host: String) {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            state = .failed("Enter the TV's IP address or pick a discovered TV.")
            return
        }

        self.host = trimmed
        pairingWasSuccessful = false
        codeInput = ""
        defaults.set(trimmed, forKey: savedHostKey)
        state = .connecting

        queue.async {
            self.remoteManager.disconnect()
            self.pairingManager.disconnect()
            self.remoteManager.connect(trimmed)
        }
    }

    func connectToSavedHostIfAvailable() {
        guard case .idle = state, let saved = defaults.string(forKey: savedHostKey), !saved.isEmpty else {
            return
        }
        connect(to: saved)
    }

    func disconnect() {
        host = nil
        state = .idle
        codeInput = ""
        queue.async {
            self.remoteManager.disconnect()
            self.pairingManager.disconnect()
        }
    }

    /// Forces the pairing flow again, e.g. when the TV rejects our certificate.
    func pairAgain() {
        guard host != nil else {
            state = .failed("Connect to a TV first.")
            return
        }
        startPairing()
    }

    /// Sends the code displayed on the TV during pairing.
    func submitCode() {
        let code = codeInput.uppercased().filter { $0.isHexDigit }
        guard code.count == 6 else {
            state = .failed("The code must be 6 hex characters (0-9, A-F).")
            return
        }
        queue.async {
            self.pairingManager.sendSecret(code)
        }
    }

    // MARK: - Commands

    func send(_ command: RemoteCommand, direction: Direction = .SHORT) {
        guard isConnected else { return }
        let press = KeyPress(command.key, direction)
        queue.async {
            self.remoteManager.send(press)
        }
    }

    /// Types into the TV's focused text field by sending Android key events.
    /// The protocol has no direct text message, so uppercase/symbol characters
    /// are sent as Shift + key.
    func sendText(_ text: String) {
        guard isConnected else { return }

        var events: [(key: Key, direction: Direction)] = []

        for character in text {
            if character == "\n" {
                events.append((.KEYCODE_ENTER, .SHORT))
                continue
            }

            var needsShift = false
            guard let key = textKey(for: character, needsShift: &needsShift) else { continue }

            if needsShift {
                events.append((.KEYCODE_SHIFT_LEFT, .START_LONG))
            }
            events.append((key, .SHORT))
            if needsShift {
                events.append((.KEYCODE_SHIFT_LEFT, .END_LONG))
            }
        }

        for (index, event) in events.enumerated() {
            queue.asyncAfter(deadline: .now() + Double(index) * 0.035) { [weak self] in
                self?.remoteManager.send(KeyPress(event.key, event.direction))
            }
        }
    }

    private func textKey(for character: Character, needsShift: inout Bool) -> Key? {
        needsShift = false

        if let scalar = character.unicodeScalars.first {
            switch scalar.value {
            case 65...90:
                needsShift = true
                return Key(rawValue: UInt(scalar.value - 65 + 29))
            case 97...122:
                return Key(rawValue: UInt(scalar.value - 97 + 29))
            case 48...57:
                return Key(rawValue: UInt(scalar.value - 48 + 7))
            default:
                break
            }
        }

        switch character {
        case " ": return .KEYCODE_SPACE
        case "\t": return .KEYCODE_TAB
        case ",": return .KEYCODE_COMMA
        case ".": return .KEYCODE_PERIOD
        case "-": return .KEYCODE_MINUS
        case "=": return .KEYCODE_EQUALS
        case "[": return .KEYCODE_LEFT_BRACKET
        case "]": return .KEYCODE_RIGHT_BRACKET
        case "\\": return .KEYCODE_BACKSLASH
        case ";": return .KEYCODE_SEMICOLON
        case "'": return .KEYCODE_APOSTROPHE
        case "/": return .KEYCODE_SLASH
        case "`": return .KEYCODE_GRAVE
        case "\u{8}": return .KEYCODE_DEL

        case "~": needsShift = true; return .KEYCODE_GRAVE
        case "!": needsShift = true; return .KEYCODE_1
        case "@": needsShift = true; return .KEYCODE_2
        case "#": needsShift = true; return .KEYCODE_3
        case "$": needsShift = true; return .KEYCODE_4
        case "%": needsShift = true; return .KEYCODE_5
        case "^": needsShift = true; return .KEYCODE_6
        case "&": needsShift = true; return .KEYCODE_7
        case "*": needsShift = true; return .KEYCODE_8
        case "(": needsShift = true; return .KEYCODE_9
        case ")": needsShift = true; return .KEYCODE_0
        case "_": needsShift = true; return .KEYCODE_MINUS
        case "+": needsShift = true; return .KEYCODE_EQUALS
        case "{": needsShift = true; return .KEYCODE_LEFT_BRACKET
        case "}": needsShift = true; return .KEYCODE_RIGHT_BRACKET
        case "|": needsShift = true; return .KEYCODE_BACKSLASH
        case ":": needsShift = true; return .KEYCODE_SEMICOLON
        case "\"": needsShift = true; return .KEYCODE_APOSTROPHE
        case "<": needsShift = true; return .KEYCODE_COMMA
        case ">": needsShift = true; return .KEYCODE_PERIOD
        case "?": needsShift = true; return .KEYCODE_SLASH

        default:
            return nil
        }
    }

    func launchApp(_ shortcut: AppShortcut) {
        guard isConnected else { return }
        let link = DeepLink(shortcut.link)
        queue.async {
            self.remoteManager.send(link)
        }
    }

    // MARK: - State handling

    private func handleRemoteState(_ remoteState: RemoteManager.RemoteState) {
        switch remoteState {
        case .connected:
            state = .connecting

        case .paired(let runningApp):
            pairingWasSuccessful = true
            state = .connected(host: host ?? "", app: runningApp)

        case .error(let error):
            switch error {
            case .connectionWaitingError:
                // The TV is reachable but this client is not paired yet.
                startPairing()
            case .connectionFailed(let underlying)
                where isCertificateRejection(underlying) && !pairingWasSuccessful:
                // Some TV firmware rejects an unpaired client certificate with
                // a TLS error instead of entering NWConnection's waiting state.
                startPairing()
            case .connectionCanceled:
                break
            default:
                state = .failed(describe(error))
            }

        default:
            break
        }
    }

    private func handlePairingState(_ pairingState: PairingManager.PairingState) {
        switch pairingState {
        case .waitingCode:
            state = .waitingForCode

        case .successPaired:
            guard let host else { return }
            pairingWasSuccessful = true
            state = .connecting
            queue.async {
                self.pairingManager.disconnect()
                self.remoteManager.connect(host)
            }

        case .error(let error):
            state = .failed(describe(error))

        default:
            break
        }
    }

    private func startPairing() {
        guard let host else { return }
        pairingWasSuccessful = false
        state = .connecting
        queue.async {
            self.pairingManager.connect(host, "GTV Remote", "iPhone")
        }
    }

    /// `errSSLXCertChainInvalid`. The TV uses this when it does not recognise
    /// the client certificate, which is normal before pairing.
    private func isCertificateRejection(_ error: Error) -> Bool {
        (error as NSError).code == -9825
    }

    private func describe(_ error: AndroidTVRemoteControlError) -> String {
        switch error {
        case .wrongCode:
            return "Wrong code. Tap Connect to get a new one."
        case .invalidCode(let description):
            return description
        case .connectionFailed(let error) where isCertificateRejection(error):
            return "The TV rejected this app's certificate. Tap \"Pair with TV again\"."
        case .connectionFailed(let error):
            return "Could not reach the TV: \(error.localizedDescription)"
        case .connectionWaitingError(let error):
            return "Waiting for the TV: \(error.localizedDescription)"
        case .receiveDataError(let error), .sendDataError(let error):
            return error.localizedDescription
        case .loadCertFromURLError:
            return "The bundled client certificate is missing."
        default:
            return "Could not connect to the TV. Check its IP and that it is awake."
        }
    }
}
