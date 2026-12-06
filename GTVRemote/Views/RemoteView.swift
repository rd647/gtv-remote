import SwiftUI
import UIKit
import AndroidTVRemoteControl

struct RemoteView: View {
    @ObservedObject var connection: TVConnection
    @State private var isKeyboardPresented = false
    @State private var keyboardText = ""

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let horizontalPadding: CGFloat = width < 360 ? 8 : 12
            let verticalPadding: CGFloat = height < 600 ? 6 : 10
            let spacing: CGFloat = height < 600 ? 6 : 10
            let heightBasedKeySize = (height - 250) / 7
            let widthBasedKeySize = (width - horizontalPadding * 2 - spacing - 52) / 6
            let keySize = min(56, max(40, min(heightBasedKeySize, widthBasedKeySize)))
            let systemButtonWidth = min(76, max(52, (width - horizontalPadding * 2 - 30) / 4))
            let appButtonHeight: CGFloat = height < 600 ? 50 : 58

            VStack(spacing: spacing) {
                statusBar

                systemControls(width: systemButtonWidth, height: keySize)

                controlDeck(keySize: keySize, spacing: spacing)

                appsSection(height: appButtonHeight)
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .sheet(isPresented: $isKeyboardPresented) {
            TVKeyboardView(
                text: $keyboardText,
                send: { connection.sendText($0) },
                sendAsKeys: { connection.sendTextAsKeyEvents($0) },
                sendKey: { connection.sendKey($0) }
            )
        }
    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "tv.fill")
                .foregroundStyle(.blue)

            if case .connected(let host, let app) = connection.state {
                Text("\(app ?? "Google TV") • \(host)")
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } else {
                Text("Connected")
                    .font(.footnote.weight(.semibold))
            }

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                Button {
                    isKeyboardPresented = true
                } label: {
                    Image(systemName: "keyboard")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Open TV keyboard")

                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .accessibilityLabel("Connected")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: 32)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func systemControls(width: CGFloat, height: CGFloat) -> some View {
        HStack(spacing: 10) {
            button(.power, width: width, height: height, tint: .systemRed)
            button(.back, width: width, height: height, tint: .systemGray)
            button(.home, width: width, height: height, tint: .systemGray)
            button(.menu, width: width, height: height, tint: .systemGray)
        }
        .frame(maxWidth: .infinity)
    }

    private func controlDeck(keySize: CGFloat, spacing: CGFloat) -> some View {
        HStack(alignment: .top, spacing: spacing) {
            navigationPad(keySize: keySize)

            VStack(spacing: spacing) {
                volumeCard(keySize: keySize)
                playbackCard(keySize: keySize)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxHeight: .infinity)
    }

    private func navigationPad(keySize: CGFloat) -> some View {
        VStack(spacing: 6) {
            sectionTitle("Navigate")

            Spacer(minLength: 0)

            VStack(spacing: 5) {
                button(.dpadUp, width: keySize, height: keySize, tint: .systemGray)

                HStack(spacing: 5) {
                    button(.dpadLeft, width: keySize, height: keySize, tint: .systemGray)
                    button(.select, width: keySize, height: keySize, tint: .systemBlue)
                    button(.dpadRight, width: keySize, height: keySize, tint: .systemGray)
                }

                button(.dpadDown, width: keySize, height: keySize, tint: .systemGray)
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        .frame(width: keySize * 3 + 20)
        .frame(maxHeight: .infinity)
    }

    private func volumeCard(keySize: CGFloat) -> some View {
        VStack(spacing: 6) {
            sectionTitle("Volume")

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                button(.volumeDown, width: keySize, height: keySize, tint: .systemGray)
                button(.mute, width: keySize, height: keySize, tint: .systemOrange)
                button(.volumeUp, width: keySize, height: keySize, tint: .systemGray)
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func playbackCard(keySize: CGFloat) -> some View {
        VStack(spacing: 6) {
            sectionTitle("Playback")

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                button(.previous, width: keySize, height: keySize, tint: .systemGray)
                button(.playPause, width: keySize, height: keySize, tint: .systemBlue)
                button(.next, width: keySize, height: keySize, tint: .systemGray)
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 6) {
                button(.rewind, width: keySize, height: keySize, tint: .systemGray)
                button(.stop, width: keySize, height: keySize, tint: .systemGray)
                button(.fastForward, width: keySize, height: keySize, tint: .systemGray)
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func appsSection(height: CGFloat) -> some View {
        VStack(spacing: 6) {
            sectionTitle("Apps")

            HStack(spacing: 6) {
                ForEach(AppShortcut.common) { app in
                    appButton(app, height: height)
                }
            }
        }
        .padding(10)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func appButton(_ app: AppShortcut, height: CGFloat) -> some View {
        Button {
            connection.launchApp(app)
        } label: {
            VStack(spacing: 3) {
                Image(systemName: app.symbol)
                    .font(.system(size: 18, weight: .semibold))

                Text(app.name)
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: height)
            .padding(.vertical, 5)
            .background(Color(uiColor: .tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .accessibilityLabel(app.name)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Buttons

    private func button(
        _ command: RemoteCommand,
        width: CGFloat,
        height: CGFloat,
        tint: UIColor = .systemBlue
    ) -> some View {
        RemoteButton(
            systemImage: command.symbol,
            tint: tint,
            width: width,
            height: height,
            onPress: { connection.send(command) },
            onHoldStart: command.supportsLongPress ? { connection.send(command, direction: .START_LONG) } : nil,
            onHoldEnd: command.supportsLongPress ? { connection.send(command, direction: .END_LONG) } : nil
        )
    }
}

private struct TVKeyboardView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var text: String
    let send: (String) -> Void
    let sendAsKeys: (String) -> Void
    let sendKey: (Key) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Text("Open a search field on the TV first. Then type here and tap Send to TV. For Disney+'s in-app letter picker, use TV Search or the regular remote arrows instead.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                TextField("Search on your TV", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .submitLabel(.send)
                    .onSubmit { sendText() }

                HStack(spacing: 8) {
                    Button {
                        sendKey(.KEYCODE_SEARCH)
                    } label: {
                        Label("TV Search", systemImage: "magnifyingglass")
                    }

                    Button {
                        sendKey(.KEYCODE_BACK)
                    } label: {
                        Label("TV Back", systemImage: "arrow.backward")
                    }
                }
                .buttonStyle(.bordered)

                HStack(spacing: 8) {
                    Button {
                        sendKey(.KEYCODE_DEL)
                    } label: {
                        Label("Backspace", systemImage: "delete.left")
                    }

                    Button {
                        sendKey(.KEYCODE_ENTER)
                    } label: {
                        Label("Enter", systemImage: "return")
                    }
                }
                .buttonStyle(.bordered)

                Spacer(minLength: 0)

                VStack(spacing: 8) {
                    Button {
                        sendText()
                    } label: {
                        Label("Send to TV", systemImage: "keyboard")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(text.isEmpty)

                    Button("Send as key presses (fallback)") {
                        guard !text.isEmpty else { return }
                        sendAsKeys(text)
                        text = ""
                    }
                    .font(.footnote)
                    .disabled(text.isEmpty)
                }
            }
            .padding()
            .navigationTitle("TV Keyboard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func sendText() {
        guard !text.isEmpty else { return }
        send(text)
        text = ""
    }
}

#Preview {
    RemoteView(connection: TVConnection())
}
