import SwiftUI
import UIKit

/// A remote key that fires a short press on tap and START_LONG / END_LONG while
/// held. Holding is handled with UIKit touch events because SwiftUI gestures do
/// not report press-down and release reliably enough for key auto-repeat.
struct RemoteButton: View {
    let systemImage: String
    let title: String?
    let tint: UIColor
    let width: CGFloat
    let height: CGFloat
    let onPress: () -> Void
    let onHoldStart: (() -> Void)?
    let onHoldEnd: (() -> Void)?

    init(
        systemImage: String,
        title: String? = nil,
        tint: UIColor = .systemBlue,
        width: CGFloat = 64,
        height: CGFloat = 56,
        onPress: @escaping () -> Void,
        onHoldStart: (() -> Void)? = nil,
        onHoldEnd: (() -> Void)? = nil
    ) {
        self.systemImage = systemImage
        self.title = title
        self.tint = tint
        self.width = width
        self.height = height
        self.onPress = onPress
        self.onHoldStart = onHoldStart
        self.onHoldEnd = onHoldEnd
    }

    var body: some View {
        RemoteButtonView(
            systemImage: systemImage,
            title: title,
            tint: tint,
            onPress: onPress,
            onHoldStart: onHoldStart,
            onHoldEnd: onHoldEnd
        )
        .frame(width: width, height: height)
        .accessibilityLabel(title ?? systemImage)
    }
}

private struct RemoteButtonView: UIViewRepresentable {
    let systemImage: String
    let title: String?
    let tint: UIColor
    let onPress: () -> Void
    let onHoldStart: (() -> Void)?
    let onHoldEnd: (() -> Void)?

    func makeCoordinator() -> RemoteButtonCoordinator {
        RemoteButtonCoordinator(onPress: onPress, onHoldStart: onHoldStart, onHoldEnd: onHoldEnd)
    }

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        button.tintColor = tint
        button.backgroundColor = tint.withAlphaComponent(0.18)
        button.layer.cornerRadius = 14
        button.layer.masksToBounds = true

        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        let image = UIImage(systemName: systemImage, withConfiguration: symbolConfig)

        if let title = title {
            var config = UIButton.Configuration.plain()
            config.image = image
            config.title = title
            config.imagePlacement = .top
            config.imagePadding = 4
            config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 4, bottom: 6, trailing: 4)
            button.configuration = config
        } else {
            button.setImage(image, for: .normal)
        }

        let coordinator = context.coordinator
        button.addTarget(coordinator, action: #selector(RemoteButtonCoordinator.touchDown), for: .touchDown)
        button.addTarget(coordinator, action: #selector(RemoteButtonCoordinator.touchUpInside), for: .touchUpInside)
        button.addTarget(coordinator, action: #selector(RemoteButtonCoordinator.touchCancelled), for: [.touchUpOutside, .touchCancel])
        return button
    }

    func updateUIView(_ uiView: UIButton, context: Context) {
        uiView.tintColor = tint
        uiView.backgroundColor = tint.withAlphaComponent(0.18)
    }

}

/// Touch handling for `RemoteButtonView`. Kept at file scope so the @objc
/// actions can be registered with UIKit.
final class RemoteButtonCoordinator: NSObject {
    private let onPress: () -> Void
    private let onHoldStart: (() -> Void)?
    private let onHoldEnd: (() -> Void)?
    private var holdTimer: Timer?
    private var isHolding = false

    init(onPress: @escaping () -> Void,
         onHoldStart: (() -> Void)?,
         onHoldEnd: (() -> Void)?) {
        self.onPress = onPress
        self.onHoldStart = onHoldStart
        self.onHoldEnd = onHoldEnd
    }

    deinit {
        holdTimer?.invalidate()
    }

    @objc func touchDown() {
        guard onHoldStart != nil else { return }
        holdTimer?.invalidate()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in
            self?.isHolding = true
            self?.onHoldStart?()
        }
    }

    @objc func touchUpInside() {
        if isHolding {
            onHoldEnd?()
        } else {
            onPress()
        }
        reset()
    }

    @objc func touchCancelled() {
        if isHolding {
            onHoldEnd?()
        }
        reset()
    }

    private func reset() {
        holdTimer?.invalidate()
        holdTimer = nil
        isHolding = false
    }
}
