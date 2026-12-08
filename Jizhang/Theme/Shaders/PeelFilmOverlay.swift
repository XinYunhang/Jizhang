import SwiftUI

/// Interactive 3D Screen-Protector Film Overlay ("卡片保护膜")
/// Supports horizontal or diagonal right-to-left peeling with cylindrical specular curl,
/// protruding right-side pull-tab ("拉耳"), soft cast shadow, haptic ticks, and elastic snap-back.
struct PeelFilmOverlay: View {
    let isCompact: Bool
    let isLightCardText: Bool
    @Binding var isPeeledOff: Bool
    var onHaptic: (() -> Void)? = nil

    @State private var dragProgress: CGFloat = 0 // 0 = intact, 1 = completely peeled off
    @State private var diagonalTilt: CGFloat = 0 // -0.35 ... +0.35 radians tilt when diagonal peeling
    @State private var isDragging: Bool = false
    @State private var didCrossThreshold: Bool = false

    private let peelThreshold: CGFloat = 0.56

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            if !isPeeledOff {
                ZStack {
                    // 1. Frosted protective film clipped to the remaining unpeeled area
                    filmBaseLayer(width: w, height: h)
                        .mask {
                            unpeeledMaskShape(width: w, height: h)
                        }

                    // 2. Curled-back 3D translucent flap + specular ridge + cast shadow (visible during drag)
                    if dragProgress > 0.01 {
                        peelCurlCanvas(width: w, height: h)
                            .allowsHitTesting(false)
                    }

                    // 3. Right-edge pull tab ("拉耳") when resting or starting peel
                    if dragProgress < 0.14 {
                        pullTabHandle
                            .position(x: w + 3, y: h * 0.54)
                            .opacity(Double(1.0 - dragProgress / 0.14))
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 5)
                        .onChanged { value in
                            if !isDragging {
                                isDragging = true
                                didCrossThreshold = false
                            }
                            let dx = max(0, -value.translation.width)
                            let rawProg = min(max(dx / max(w * 0.88, 60), 0), 1.05)
                            dragProgress = rawProg
                            // Compute gentle diagonal angle from vertical drag component
                            let dy = value.translation.height
                            diagonalTilt = max(-0.34, min(0.34, dy / max(h * 1.4, 80)))

                            if rawProg >= peelThreshold && !didCrossThreshold {
                                didCrossThreshold = true
                                onHaptic?()
                            } else if rawProg < peelThreshold && didCrossThreshold {
                                didCrossThreshold = false
                            }
                        }
                        .onEnded { value in
                            isDragging = false
                            let velocityBoost = max(0, -value.predictedEndTranslation.width) / max(w, 100)
                            if dragProgress >= peelThreshold || velocityBoost > 0.85 {
                                withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                                    dragProgress = 1.12
                                }
                                onHaptic?()
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(220))
                                    withAnimation(.easeOut(duration: 0.18)) {
                                        isPeeledOff = true
                                        dragProgress = 0
                                        diagonalTilt = 0
                                    }
                                }
                            } else {
                                // Elastic snap-back
                                withAnimation(.spring(response: 0.44, dampingFraction: 0.68)) {
                                    dragProgress = 0
                                    diagonalTilt = 0
                                }
                            }
                        }
                )
            }
        }
    }

    // MARK: - Frosted Privacy Film Surface

    private func filmBaseLayer(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Semi-opaque frosted privacy blur covering balance
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(0.94)

            // Diagonal plastic sheen lines across the film
            LinearGradient(
                stops: [
                    .init(color: Color.white.opacity(0.28), location: 0.0),
                    .init(color: Color.white.opacity(0.06), location: 0.35),
                    .init(color: Color.white.opacity(0.22), location: 0.58),
                    .init(color: Color.white.opacity(0.04), location: 1.0),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Prompt capsule
            HStack(spacing: 4) {
                Image(systemName: "arrow.left")
                    .font(.system(size: isCompact ? 10 : 12, weight: .bold))
                Text(isCompact ? "撕膜查看" : "滑动撕膜查看余额")
                    .font(.system(size: isCompact ? 11 : 13, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(isLightCardText ? Color.white.opacity(0.92) : Color.black.opacity(0.75))
            .padding(.horizontal, isCompact ? 10 : 14)
            .padding(.vertical, isCompact ? 5 : 7)
            .background(
                Capsule()
                    .fill(isLightCardText ? Color.black.opacity(0.22) : Color.white.opacity(0.65))
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8)
                    )
            )
            .offset(y: isCompact ? 2 : 6)
        }
        .clipShape(RoundedRectangle(cornerRadius: isCompact ? 20 : 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: isCompact ? 20 : 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.42), lineWidth: 1)
        )
    }

    // MARK: - Unpeeled Polygon Mask

    private func unpeeledMaskShape(width: CGFloat, height: CGFloat) -> some View {
        let foldX = width * (1.0 - dragProgress)
        let slant = tan(diagonalTilt) * (height * 0.5)
        return Path { path in
            path.move(to: CGPoint(x: -10, y: -10))
            path.addLine(to: CGPoint(x: foldX - slant, y: -10))
            path.addLine(to: CGPoint(x: foldX + slant, y: height + 10))
            path.addLine(to: CGPoint(x: -10, y: height + 10))
            path.closeSubpath()
        }
    }

    // MARK: - 3D Cylindrical Curl Flap Canvas

    private func peelCurlCanvas(width: CGFloat, height: CGFloat) -> some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let p = min(max(dragProgress, 0), 1.1)
            let foldCenterX = w * (1.0 - p)
            let slant = tan(diagonalTilt) * (h * 0.5)

            let topFold = CGPoint(x: foldCenterX - slant, y: 0)
            let botFold = CGPoint(x: foldCenterX + slant, y: h)

            // Width of the folded-back translucent sheet flap
            let flapSpan = min(w * p * 0.62, w * 0.48)
            let curlLift = sin(min(p, 1.0) * .pi) * (isCompact ? 10 : 18)

            let topFlapEnd = CGPoint(x: topFold.x - flapSpan, y: -curlLift * 0.45)
            let botFlapEnd = CGPoint(x: botFold.x - flapSpan * 0.86, y: h + curlLift * 0.55)

            // 1. Cast shadow onto the revealed area to the right of the fold line
            var shadowPath = Path()
            shadowPath.move(to: topFold)
            shadowPath.addLine(to: CGPoint(x: topFold.x + 26, y: 0))
            shadowPath.addLine(to: CGPoint(x: botFold.x + 26, y: h))
            shadowPath.addLine(to: botFold)
            shadowPath.closeSubpath()

            ctx.fill(
                shadowPath,
                with: .linearGradient(
                    Gradient(colors: [Color.black.opacity(0.28), Color.black.opacity(0.0)]),
                    startPoint: CGPoint(x: foldCenterX, y: h * 0.5),
                    endPoint: CGPoint(x: foldCenterX + 26, y: h * 0.5)
                )
            )

            // 2. Folded translucent plastic film flap (reflects left of fold line)
            var flapPath = Path()
            flapPath.move(to: topFold)
            flapPath.addQuadCurve(
                to: topFlapEnd,
                control: CGPoint(x: (topFold.x + topFlapEnd.x) * 0.5, y: -curlLift * 0.25)
            )
            flapPath.addLine(to: botFlapEnd)
            flapPath.addQuadCurve(
                to: botFold,
                control: CGPoint(x: (botFold.x + botFlapEnd.x) * 0.5, y: h + curlLift * 0.35)
            )
            flapPath.closeSubpath()

            // Specular cylindrical reflection gradient across the folded sheet
            let sheenGrad = Gradient(stops: [
                .init(color: Color.white.opacity(0.16), location: 0.0),
                .init(color: Color.white.opacity(0.52), location: 0.32),
                .init(color: Color.white.opacity(0.88), location: 0.78),
                .init(color: Color.white.opacity(0.96), location: 0.94),
                .init(color: Color.black.opacity(0.18), location: 1.0),
            ])
            ctx.fill(
                flapPath,
                with: .linearGradient(
                    sheenGrad,
                    startPoint: CGPoint(x: foldCenterX - flapSpan, y: h * 0.5),
                    endPoint: CGPoint(x: foldCenterX, y: h * 0.5)
                )
            )

            // Crisp translucent plastic border around peeled sheet
            ctx.stroke(flapPath, with: .color(Color.white.opacity(0.72)), lineWidth: 1.2)

            // 3. Bright cylindrical fold highlight ridge
            var ridge = Path()
            ridge.move(to: topFold)
            ridge.addLine(to: botFold)
            ctx.stroke(ridge, with: .color(Color.white.opacity(0.92)), lineWidth: 2.2)
        }
    }

    // MARK: - Right-Edge Pull Tab ("拉耳")

    private var pullTabHandle: some View {
        ZStack {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule()
                        .fill(Color.white.opacity(0.45))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.85), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.16), radius: 4, x: 1, y: 1)

            HStack(spacing: 1.5) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.black.opacity(0.32))
                        .frame(width: 1.2, height: isCompact ? 8 : 11)
                }
            }
        }
        .frame(width: isCompact ? 13 : 16, height: isCompact ? 24 : 32)
    }
}
