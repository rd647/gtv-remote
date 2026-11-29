import SwiftUI
import UIKit
import AndroidTVRemoteControl

struct RemoteView: View {
    @ObservedObject var connection: TVConnection

    private let buttonWidth: CGFloat = 64
    private let buttonHeight: CGFloat = 56

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                statusCard

                systemControls

                dpad

                volumeControls

                mediaControls

                appsSection
            }
            .padding(.vertical)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var statusCard: some View {
        HStack(spacing: 8) {
            Image(systemName: "tv.fill")
            if case .connected(let host, let app) = connection.state {
                VStack(alignment: .leading, spacing: 2) {
                    Text(host)
                        .font(.subheadline.weight(.semibold))
                    Text(app ?? "Google TV")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Circle()
                .fill(Color.green)
                .frame(width: 10, height: 10)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .padding(.horizontal)
    }

    private var systemControls: some View {
        HStack(spacing: 18) {
            smallButton(.power, tint: .systemRed)
            smallButton(.back)
            smallButton(.home)
            smallButton(.menu)
        }
    }

    private var dpad: some View {
        VStack(spacing: 8) {
            Text("Navigation")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 6) {
                keyButton(.dpadUp)
                HStack(spacing: 6) {
                    keyButton(.dpadLeft)
                    keyButton(.select, tint: .systemBlue)
                    keyButton(.dpadRight)
                }
                keyButton(.dpadDown)
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
    }

    private var volumeControls: some View {
        VStack(spacing: 10) {
            Text("Volume")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 18) {
                keyButton(.volumeDown)
                keyButton(.mute, tint: .systemOrange)
                keyButton(.volumeUp)
            }
        }
        .padding()
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
    }

    private var mediaControls: some View {
        VStack(spacing: 10) {
            Text("Playback")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 12) {
                keyButton(.rewind)
                keyButton(.previous)
                keyButton(.playPause, tint: .systemBlue)
                keyButton(.next)
                keyButton(.fastForward)
            }
            keyButton(.stop)
        }
        .padding()
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
    }

    private var appsSection: some View {
        VStack(spacing: 10) {
            Text("Apps")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
                ForEach(AppShortcut.common) { app in
                    Button {
                        connection.launchApp(app)
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: app.symbol)
                                .font(.title2)
                            Text(app.name)
                                .font(.caption)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color(uiColor: .tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.primary)
                }
            }
        }
        .padding()
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
    }

    // MARK: - Buttons

    private func keyButton(_ command: RemoteCommand, tint: UIColor = .systemBlue) -> some View {
        RemoteButton(
            systemImage: command.symbol,
            tint: tint,
            width: buttonWidth,
            height: buttonHeight,
            onPress: { connection.send(command) },
            onHoldStart: command.supportsLongPress ? { connection.send(command, direction: .START_LONG) } : nil,
            onHoldEnd: command.supportsLongPress ? { connection.send(command, direction: .END_LONG) } : nil
        )
    }

    private func smallButton(_ command: RemoteCommand, tint: UIColor = .systemGray) -> some View {
        RemoteButton(
            systemImage: command.symbol,
            title: nil,
            tint: tint,
            width: 56,
            height: 48,
            onPress: { connection.send(command) }
        )
    }
}

#Preview {
    RemoteView(connection: TVConnection())
}
