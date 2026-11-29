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

/// Minimal protobuf encoder for `RemoteMessage.remote_ime_batch_edit` (field 21).
/// The bundled Swift package exposes key injection but not IME text injection.
private struct ImeBatchEditRequest: RequestDataProtocol {
    let text: String
    let imeCounter: Int32
    let fieldCounter: Int32

    var data: Data {
        let cursor = Int32(max(0, text.count - 1))

        var imeObject = Data()
        gtvAppendInt(1, value: cursor, to: &imeObject)
        gtvAppendInt(2, value: cursor, to: &imeObject)
        gtvAppendBytes(3, bytes: Data(text.utf8), to: &imeObject)

        var editInfo = Data()
        gtvAppendInt(1, value: 1, to: &editInfo)
        gtvAppendBytes(2, bytes: imeObject, to: &editInfo)

        var batchEdit = Data()
        gtvAppendInt(1, value: imeCounter, to: &batchEdit)
        gtvAppendInt(2, value: fieldCounter, to: &batchEdit)
        gtvAppendBytes(3, bytes: editInfo, to: &batchEdit)

        var message = Data()
        gtvAppendBytes(21, bytes: batchEdit, to: &message)
        return message
    }
}

private func gtvAppendVarint(_ value: UInt64, to data: inout Data) {
    var value = value
    repeat {
        var byte = UInt8(value & 0x7F)
        value >>= 7
        if value != 0 {
            byte |= 0x80
        }
        data.append(byte)
    } while value != 0
}

private func gtvAppendTag(_ field: UInt32, wireType: UInt8, to data: inout Data) {
    gtvAppendVarint((UInt64(field) << 3) | UInt64(wireType), to: &data)
}

private func gtvAppendInt(_ field: UInt32, value: Int32, to data: inout Data) {
    guard value != 0 else { return }
    gtvAppendTag(field, wireType: 0, to: &data)
    gtvAppendVarint(UInt64(bitPattern: Int64(value)), to: &data)
}

private func gtvAppendBytes(_ field: UInt32, bytes: Data, to data: inout Data) {
    gtvAppendTag(field, wireType: 2, to: &data)
    gtvAppendVarint(UInt64(bytes.count), to: &data)
    data.append(bytes)
}

private func gtvReadVarint(_ data: Data, offset: inout Int) -> UInt64? {
    var result: UInt64 = 0
    var shift: UInt64 = 0

    while offset < data.count, shift < 64 {
        let byte = data[data.startIndex + offset]
        offset += 1
        result |= UInt64(byte & 0x7F) << shift
        if byte & 0x80 == 0 {
            return result
        }
        shift += 7
    }

    return nil
}

private func gtvSkipField(_ data: Data, offset: inout Int, wireType: UInt8) -> Bool {
    switch wireType {
    case 0:
        return gtvReadVarint(data, offset: &offset) != nil
    case 1:
        guard offset + 8 <= data.count else { return false }
        offset += 8
        return true
    case 2:
        guard let length = gtvReadVarint(data, offset: &offset),
              length <= UInt64(data.count - offset) else { return false }
        offset += Int(length)
        return true
    case 5:
        guard offset + 4 <= data.count else { return false }
        offset += 4
        return true
    default:
        return false
    }
}

private func gtvNextDelimitedFrame(from buffer: inout Data) -> Data? {
    var offset = 0
    var length: UInt64 = 0
    var shift: UInt64 = 0

    while offset < buffer.count {
        let byte = buffer[buffer.startIndex + offset]
        offset += 1
        length |= UInt64(byte & 0x7F) << shift

        if byte & 0x80 == 0 {
            guard length > 0, length < 1_048_576 else {
                buffer.removeAll()
                return nil
            }
            let size = Int(length)
            guard offset + size <= buffer.count else { return nil }
            let start = buffer.startIndex + offset
            let end = start + size
            let frame = buffer.subdata(in: start..<end)
            buffer.removeSubrange(buffer.startIndex..<end)
            return frame
        }

        shift += 7
        if shift >= 64 {
            buffer.removeAll()
            return nil
        }
    }

    return nil
}

private func gtvImeCounters(from frame: Data) -> (ime: Int32, field: Int32)? {
    var offset = 0

    while offset < frame.count {
        guard let tag = gtvReadVarint(frame, offset: &offset) else { return nil }
        let field = UInt32(tag >> 3)
        let wireType = UInt8(tag & 0x07)

        if field == 21, wireType == 2 {
            guard let length = gtvReadVarint(frame, offset: &offset),
                  length < 1_048_576,
                  offset + Int(length) <= frame.count else { return nil }
            let start = frame.startIndex + offset
            let end = start + Int(length)
            return gtvParseImeBatchEdit(frame.subdata(in: start..<end))
        }

        guard gtvSkipField(frame, offset: &offset, wireType: wireType) else { return nil }
    }

    return nil
}

private func gtvParseImeBatchEdit(_ data: Data) -> (ime: Int32, field: Int32)? {
    var ime: Int32 = 0
    var fieldCounter: Int32 = 0
    var offset = 0

    while offset < data.count {
        guard let tag = gtvReadVarint(data, offset: &offset) else { return nil }
        let field = UInt32(tag >> 3)
        let wireType = UInt8(tag & 0x07)

        switch (field, wireType) {
        case (1, 0):
            guard let value = gtvReadVarint(data, offset: &offset) else { return nil }
            ime = Int32(truncatingIfNeeded: value)
        case (2, 0):
            guard let value = gtvReadVarint(data, offset: &offset) else { return nil }
            fieldCounter = Int32(truncatingIfNeeded: value)
        default:
            guard gtvSkipField(data, offset: &offset, wireType: wireType) else { return nil }
        }
    }

    return (ime, fieldCounter)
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
    private var imeCounter: Int32 = 0
    private var imeFieldCounter: Int32 = 0
    private var receiveBuffer = Data()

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

        remoteManager.receiveData = { [weak self] data, _ in
            guard let self, let data else { return }
            self.queue.sync {
                self.handleRawRemoteData(data)
            }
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
            self.imeCounter = 0
            self.imeFieldCounter = 0
            self.receiveBuffer.removeAll()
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
            self.imeCounter = 0
            self.imeFieldCounter = 0
            self.receiveBuffer.removeAll()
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

    func sendKey(_ key: Key, direction: Direction = .SHORT) {
        guard isConnected else { return }
        queue.async {
            self.remoteManager.send(KeyPress(key, direction))
        }
    }

    /// Sends a timed sequence of key presses. Used to walk a TV's own on-screen
    /// keyboard: move to a letter, then press OK to click it.
    func sendKeySequence(_ keys: [Key], interval: TimeInterval = 0.06) {
        guard isConnected, !keys.isEmpty else { return }

        for (index, key) in keys.enumerated() {
            queue.asyncAfter(deadline: .now() + Double(index) * interval) { [weak self] in
                self?.remoteManager.send(KeyPress(key, .SHORT))
            }
        }
    }

    /// Types into the TV's focused text field using the remote protocol's IME
    /// batch-edit message. This works with apps such as Disney+ that ignore
    /// individual injected key presses in their search fields.
    func sendText(_ text: String) {
        guard isConnected, !text.isEmpty else { return }

        queue.async {
            self.remoteManager.send(
                ImeBatchEditRequest(
                    text: text,
                    imeCounter: self.imeCounter,
                    fieldCounter: self.imeFieldCounter
                )
            )
        }
    }

    /// Legacy fallback for apps that do not implement IME batch edits.
    /// Sends one Android key event per character, with Shift for capitals and
    /// symbols. Emoji and non-Latin characters are skipped.
    func sendTextAsKeyEvents(_ text: String) {
        guard isConnected, !text.isEmpty else { return }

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

    private func handleRawRemoteData(_ data: Data) {
        receiveBuffer.append(data)

        while let frame = gtvNextDelimitedFrame(from: &receiveBuffer) {
            guard let counters = gtvImeCounters(from: frame) else { continue }
            imeCounter = counters.ime
            imeFieldCounter = counters.field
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
