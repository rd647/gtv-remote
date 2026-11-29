import SwiftUI

struct ConnectView: View {
    @ObservedObject var connection: TVConnection
    @ObservedObject var discovery: TVDiscovery
    @State private var ipAddress = ""

    var body: some View {
        Form {
            Section {
                statusView
            }

            if case .waitingForCode = connection.state {
                Section("Pair your TV") {
                    Text("Enter the 6-character code shown on your TV (0-9, A-F).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    HStack {
                        TextField("A1B2C3", text: $connection.codeInput)
                            .textInputAutocapitalization(.characters)
                            .disableAutocorrection(true)
                            .font(.system(.title3, design: .monospaced))
                            .textFieldStyle(.roundedBorder)
                            .onChange(of: connection.codeInput) { newValue in
                                connection.codeInput = String(newValue.uppercased().prefix(6))
                            }

                        Button("Send") {
                            connection.submitCode()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }

            Section("Found on your network") {
                if discovery.devices.isEmpty {
                    HStack {
                        if discovery.isSearching {
                            ProgressView()
                        }
                        Text(discovery.isSearching ? "Searching for Google TVs…" : "No TVs found. You can enter an IP below.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Button("Search again") {
                        discovery.refresh()
                    }
                } else {
                    ForEach(discovery.devices) { device in
                        Button {
                            connection.connect(to: device.host)
                        } label: {
                            HStack {
                                Image(systemName: "tv")
                                VStack(alignment: .leading) {
                                    Text(device.name)
                                    Text(device.host)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }
            }

            Section("Connect manually") {
                TextField("TV IP address", text: $ipAddress)
                    .keyboardType(.numbersAndPunctuation)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .textFieldStyle(.roundedBorder)

                Button("Connect") {
                    connection.connect(to: ipAddress)
                }
                .buttonStyle(.borderedProminent)
                .disabled(ipAddress.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Section {
                Text("Your iPhone and TV must be on the same Wi-Fi network. On the TV, the IP is under Settings → Network & Internet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var statusView: some View {
        switch connection.state {
        case .idle:
            Label("Ready to connect", systemImage: "antenna.radiowaves.left.and.right")
                .foregroundStyle(.secondary)
        case .connecting:
            HStack {
                ProgressView()
                Text("Connecting to TV…")
            }
        case .waitingForCode:
            Label("Waiting for the pairing code", systemImage: "lock.open")
                .foregroundStyle(.orange)
        case .connected(let host, _):
            Label("Connected to \(host)", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)

                if connection.canPair {
                    Button("Pair with TV again") {
                        connection.pairAgain()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }
}
