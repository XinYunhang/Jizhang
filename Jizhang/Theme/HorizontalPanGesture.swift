import SwiftUI
import UIKit

/// Native iOS UIPanGestureRecognizer bridged via SwiftUI `UIGestureRecognizerRepresentable`.
/// Only begins when horizontal motion dominates (`abs(vx) > abs(vy)`), so horizontal card/ruler/film drags
/// work at 120Hz inside vertical `ScrollView`s without ever blocking vertical scrolling or taps!
struct HorizontalPanGesture: UIGestureRecognizerRepresentable {
    /// Minimum horizontal-to-vertical ratio required to claim the gesture (default 1.0 = horizontal dominates).
    var horizontalBias: CGFloat = 1.0
    /// Optional: only allow right-to-left drag (useful for protective peel film!).
    var leftwardOnly: Bool = false
    var onChanged: (CGSize, CGPoint) -> Void
    var onEnded: (CGSize, CGPoint) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator(horizontalBias: horizontalBias, leftwardOnly: leftwardOnly)
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.horizontalBias = horizontalBias
        context.coordinator.leftwardOnly = leftwardOnly
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let t = recognizer.translation(in: recognizer.view)
        let v = recognizer.velocity(in: recognizer.view)
        let size = CGSize(width: t.x, height: t.y)

        switch recognizer.state {
        case .began, .changed:
            onChanged(size, v)
        case .ended, .cancelled, .failed:
            onEnded(size, v)
            recognizer.setTranslation(.zero, in: recognizer.view)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var horizontalBias: CGFloat
        var leftwardOnly: Bool

        init(horizontalBias: CGFloat, leftwardOnly: Bool) {
            self.horizontalBias = horizontalBias
            self.leftwardOnly = leftwardOnly
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            if leftwardOnly && v.x > 10 {
                return false
            }
            return abs(v.x) > abs(v.y) * horizontalBias
        }
    }
}
