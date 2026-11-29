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

private struct TVGridPosition: Equatable {
    var row: Int
    var column: Int
}

private enum TVLetterLayout: String, CaseIterable, Identifiable {
    case strip
    case grid13

    var id: String { rawValue }

    var name: String {
        switch self {
        case .strip: return "A–Z strip"
        case .grid13: return "A–M / N–Z"
        }
    }

    var rows: [String] {
        switch self {
        case .strip: return ["ABCDEFGHIJKLMNOPQRSTUVWXYZ"]
        case .grid13: return ["ABCDEFGHIJKLM", "NOPQRSTUVWXYZ"]
        }
    }

    private var maxColumn: Int {
        rows.map(\.count).max() ?? 1
    }

    func position(of letter: Character) -> TVGridPosition? {
        for (rowIndex, row) in rows.enumerated() {
            let characters = Array(row)
            if let column = characters.firstIndex(of: letter) {
                return TVGridPosition(row: rowIndex, column: column)
            }
        }
        return nil
    }

    func letter(at position: TVGridPosition) -> String? {
        guard position.row >= 0, position.row < rows.count else { return nil }
        let characters = Array(rows[position.row])
        guard position.column >= 0, position.column < characters.count else { return nil }
        return String(characters[position.column])
    }

    func clamped(_ position: TVGridPosition) -> TVGridPosition {
        let row = min(max(position.row, 0), rows.count - 1)
        let column = min(max(position.column, 0), Array(rows[row]).count - 1)
        return TVGridPosition(row: row, column: column)
    }

    /// Moves the TV highlight from one letter to another using D-pad presses.
    func moveKeys(from start: TVGridPosition, to end: TVGridPosition) -> [Key] {
        var keys: [Key] = []

        if end.row < start.row {
            keys.append(contentsOf: Array(
                repeating: Key.KEYCODE_DPAD_UP,
                count: start.row - end.row
            ))
        } else if end.row > start.row {
            keys.append(contentsOf: Array(
                repeating: Key.KEYCODE_DPAD_DOWN,
                count: end.row - start.row
            ))
        }

        if end.column < start.column {
            keys.append(contentsOf: Array(
                repeating: Key.KEYCODE_DPAD_LEFT,
                count: start.column - end.column
            ))
        } else if end.column > start.column {
            keys.append(contentsOf: Array(
                repeating: Key.KEYCODE_DPAD_RIGHT,
                count: end.column - start.column
            ))
        }

        return keys
    }

    /// Moves the highlight to the first letter, assuming TV navigation clamps
    /// at the edges instead of wrapping around.
    func resetKeys() -> [Key] {
        let up = max(0, rows.count - 1)
        let left = max(0, maxColumn - 1)
        return Array(repeating: Key.KEYCODE_DPAD_UP, count: up)
            + Array(repeating: Key.KEYCODE_DPAD_LEFT, count: left)
    }
}

private struct TVKeyboardView: View {
    private enum InputMode: String {
        case text
        case click
    }

    @Environment(\.dismiss) private var dismiss
    @Binding var text: String
    let send: (String) -> Void
    let sendAsKeys: (String) -> Void
    let sendKey: (Key) -> Void

    @State private var mode: InputMode = .text
    @State private var layout: TVLetterLayout = .strip
    @State private var current = TVGridPosition(row: 0, column: 0)
    @State private var resetToFirstLetter = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Input mode", selection: $mode) {
                    Text("Text").tag(InputMode.text)
                    Text("Click letters").tag(InputMode.click)
                }
                .pickerStyle(.segmented)
                .onChange(of: mode) { _ in text = "" }

                if mode == .text {
                    textKeyboard
                } else {
                    clickKeyboard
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

    private var textKeyboard: some View {
        VStack(spacing: 14) {
            Text("Sends text through the remote protocol's IME message. For Disney+'s letter picker, switch to Click letters.")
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
                    sendKey(.KEYCODE_BACK)
                } label: {
                    Label("TV Back", systemImage: "arrow.backward")
                }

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
    }

    private var clickKeyboard: some View {
        VStack(spacing: 10) {
            Text("Tap a letter and the remote will move the TV highlight and press OK. Tap Reset to A first if the TV highlight is somewhere else.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Picker("TV layout", selection: $layout) {
                ForEach(TVLetterLayout.allCases) { option in
                    Text(option.name).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: layout) { _ in
                current = TVGridPosition(row: 0, column: 0)
            }

            HStack(spacing: 8) {
                Text("TV focus: \(layout.letter(at: current) ?? "?")")
                    .font(.caption.weight(.semibold))

                Spacer(minLength: 0)

                Toggle("Reset first", isOn: $resetToFirstLetter)
                    .font(.caption)
                    .labelsHidden()

                Text("Reset first")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            letterGrid

            HStack(spacing: 8) {
                Button {
                    nudge(.KEYCODE_DPAD_LEFT, columnDelta: -1)
                } label: {
                    Image(systemName: "chevron.left")
                }
                Button {
                    nudge(.KEYCODE_DPAD_UP, rowDelta: -1)
                } label: {
                    Image(systemName: "chevron.up")
                }
                Button {
                    connection.sendKeySequence([Key.KEYCODE_DPAD_CENTER])
                } label: {
                    Image(systemName: "circle")
                }
                Button {
                    nudge(.KEYCODE_DPAD_DOWN, rowDelta: 1)
                } label: {
                    Image(systemName: "chevron.down")
                }
                Button {
                    nudge(.KEYCODE_DPAD_RIGHT, columnDelta: 1)
                } label: {
                    Image(systemName: "chevron.right")
                }
            }
            .buttonStyle(.bordered)

            HStack(spacing: 8) {
                Button("Reset to A") {
                    resetFocus()
                }
                .buttonStyle(.bordered)

                Button("Clear iPhone Text") {
                    text = ""
                }
                .buttonStyle(.bordered)
            }

            if !text.isEmpty {
                Text("Clicked: \(text)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var letterGrid: some View {
        if layout == .strip {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    letterButtons(layout.rows[0], rowIndex: 0)
                }
            }
            .frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 4) {
                ForEach(layout.rows.indices, id: \.self) { rowIndex in
                    HStack(spacing: 4) {
                        letterButtons(layout.rows[rowIndex], rowIndex: rowIndex)
                    }
                }
            }
        }
    }

    private func letterButtons(_ row: String, rowIndex: Int) -> some View {
        let characters = Array(row)

        return ForEach(characters.indices, id: \.self) { column in
            Button {
                click(characters[column])
            } label: {
                Text(String(characters[column]))
                    .font(.caption.weight(.semibold))
                    .frame(width: 24, height: 30)
                    .background(
                        current == TVGridPosition(row: rowIndex, column: column)
                            ? Color.accentColor.opacity(0.28)
                            : Color.secondary.opacity(0.12)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Click \(characters[column]) on TV")
        }
    }

    private func sendText() {
        guard !text.isEmpty else { return }
        send(text)
        text = ""
    }

    private func click(_ letter: Character) {
        guard let target = layout.position(of: letter) else { return }

        var keys: [Key] = []
        var start = current

        if resetToFirstLetter {
            keys.append(contentsOf: layout.resetKeys())
            start = TVGridPosition(row: 0, column: 0)
        }

        keys.append(contentsOf: layout.moveKeys(from: start, to: target))
        keys.append(Key.KEYCODE_DPAD_CENTER)

        connection.sendKeySequence(keys)
        current = target
        text.append(letter)
    }

    private func nudge(_ key: Key, rowDelta: Int = 0, columnDelta: Int = 0) {
        connection.sendKeySequence([key])
        current = layout.clamped(
            TVGridPosition(
                row: current.row + rowDelta,
                column: current.column + columnDelta
            )
        )
    }

    private func resetFocus() {
        connection.sendKeySequence(layout.resetKeys())
        current = TVGridPosition(row: 0, column: 0)
    }
}

#Preview {
    RemoteView(connection: TVConnection())
}
