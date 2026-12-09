import SwiftUI

/// High-Realism 3D Matte-PET Screen-Protector Film Overlay ("卡片保护膜")
/// Uses Metal matte-PET micro-grain & iridescent sheen shader + true mathematical polygon reflection
/// across a live free-angle peel crease line, cylindrical specular roll lighting, cast shadow, and peel crackle haptics.
struct PeelFilmOverlay: View {
    let isCompact: Bool
    let isLightCardText: Bool
    @Binding var isPeeledOff: Bool
    var onHaptic: (() -> Void)? = nil

    @State private var peelProgress: CGFloat = 0        // 0 = intact, 1 = completely peeled
    @State private var peelAngle: CGFloat = 0           // -0.45 ... +0.45 rad (auto-follows diagonal pull!)
    @State private var isDragging: Bool = false
    @State private var lastCrackleBucket: Int = 0

    private let peelThreshold: CGFloat = 0.56

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            if !isPeeledOff {
                ZStack {
                    // 1. Matte-frosted PET film clipped precisely to the unpeeled left polygon
                    unpeeledFilmLayer(width: w, height: h)
                        .mask {
                            unpeeledPolygon(width: w, height: h)
                        }

                    // 2. Real reflected 3D peeled-back plastic corner + cylindrical specular roll + cast shadow
                    if peelProgress > 0.008 {
                        realisticCurlCanvas(width: w, height: h)
                            .allowsHitTesting(false)
                    }

                    // 3. Embossed translucent PET pull-tab ("拉耳") on right edge when resting
                    if peelProgress < 0.12 {
                        petPullTab
                            .position(x: w + 2.5, y: h * 0.52)
                            .opacity(Double(1.0 - peelProgress / 0.12))
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 4)
                        .onChanged { value in
                            if !isDragging {
                                isDragging = true
                                lastCrackleBucket = 0
                            }
                            let dx = max(0, -value.translation.width)
                            let rawProg = min(max(dx / max(w * 0.92, 64), 0), 1.08)
                            peelProgress = rawProg

                            // Natural diagonal tilt follows finger Y relative to start
                            let dy = value.translation.height
                            let targetAngle = max(-0.42, min(0.42, dy / max(h * 1.25, 72)))
                            peelAngle = targetAngle

                            // Progressive delicate peel-crackle haptic every ~8% of pull
                            let bucket = Int(rawProg / 0.08)
                            if bucket != lastCrackleBucket {
                                lastCrackleBucket = bucket
                                onHaptic?()
                            }
                        }
                        .onEnded { value in
                            isDragging = false
                            let velocityBoost = max(0, -value.predictedEndTranslation.width) / max(w, 100)
                            if peelProgress >= peelThreshold || velocityBoost > 0.88 {
                                withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                                    peelProgress = 1.18
                                }
                                onHaptic?()
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(210))
                                    withAnimation(.easeOut(duration: 0.16)) {
                                        isPeeledOff = true
                                        peelProgress = 0
                                        peelAngle = 0
                                    }
                                }
                            } else {
                                withAnimation(.interpolatingSpring(stiffness: 240, damping: 19)) {
                                    peelProgress = 0
                                    peelAngle = 0
                                }
                            }
                        }
                )
            }
        }
    }

    // MARK: - Unpeeled Matte PET Layer (Metal Micro-Grain + Frosted Blur)

    private func unpeeledFilmLayer(width: CGFloat, height: CGFloat) -> some View {
        let corner: CGFloat = isCompact ? 20 : 24
        let progFloat = Float(peelProgress)
        let lightFlag: Float = isLightCardText ? 1.0 : 0.0

        return ZStack {
            // Underlying optical frosted diffusion
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(0.95)

            // Metal matte-PET micro-grain & iridescent sheen overlay
            Rectangle()
                .fill(Color.white.opacity(0.52))
                .visualEffect { content, proxy in
                    content.colorEffect(
                        ShaderLibrary.matteFilmSurface(
                            .float2(proxy.size),
                            .float(progFloat),
                            .float(lightFlag)
                        )
                    )
                }
                .blendMode(.plusLighter)
                .opacity(0.42)

            // Subtle crisp frosted prompt
            HStack(spacing: 4) {
                Image(systemName: "arrow.left")
                    .font(.system(size: isCompact ? 10 : 12, weight: .bold))
                Text(isCompact ? "撕膜查看" : "滑动撕膜查看余额")
                    .font(.system(size: isCompact ? 11 : 13, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(isLightCardText ? Color.white.opacity(0.94) : Color.black.opacity(0.76))
            .padding(.horizontal, isCompact ? 10 : 14)
            .padding(.vertical, isCompact ? 5 : 7)
            .background(
                Capsule()
                    .fill(isLightCardText ? Color.black.opacity(0.24) : Color.white.opacity(0.72))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.45), lineWidth: 0.8))
            )
            .offset(y: isCompact ? 2 : 6)
        }
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.75), Color.white.opacity(0.22), Color.white.opacity(0.65)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )
        )
    }

    // MARK: - Geometric Peel Crease Math

    private func creaseLine(width w: CGFloat, height h: CGFloat) -> (p0: CGPoint, p1: CGPoint, normal: CGPoint) {
        let foldX = w * (1.0 - peelProgress * 0.96)
        let slant = tan(peelAngle) * (h * 0.5)
        let top = CGPoint(x: foldX - slant, y: 0)
        let bot = CGPoint(x: foldX + slant, y: h)
        let dx = bot.x - top.x
        let dy = bot.y - top.y
        let len = max(hypot(dx, dy), 0.001)
        // Outward normal pointing toward peeled (right) side
        let nx = dy / len
        let ny = -dx / len
        return (top, bot, CGPoint(x: nx, y: ny))
    }

    private func unpeeledPolygon(width w: CGFloat, height h: CGFloat) -> some View {
        let line = creaseLine(width: w, height: h)
        return Path { path in
            path.move(to: CGPoint(x: -16, y: -16))
            path.addLine(to: CGPoint(x: line.p0.x, y: -16))
            path.addLine(to: line.p0)
            path.addLine(to: line.p1)
            path.addLine(to: CGPoint(x: line.p1.x, y: h + 16))
            path.addLine(to: CGPoint(x: -16, y: h + 16))
            path.closeSubpath()
        }
    }

    private func reflectPoint(_ pt: CGPoint, across p0: CGPoint, normal n: CGPoint) -> CGPoint {
        let vx = pt.x - p0.x
        let vy = pt.y - p0.y
        let dot = vx * n.x + vy * n.y
        return CGPoint(x: pt.x - 2 * dot * n.x, y: pt.y - 2 * dot * n.y)
    }

    /// Clips the card rectangle to the half-plane on the peeled (right) side of the crease line,
    /// returning the exact corner polygon that physically lifted off the card!
    private func peeledRightHalfPolygon(width w: CGFloat, height h: CGFloat, p0: CGPoint, normal n: CGPoint) -> [CGPoint] {
        let rectPts: [CGPoint] = [
            CGPoint(x: 0, y: 0),
            CGPoint(x: w, y: 0),
            CGPoint(x: w, y: h),
            CGPoint(x: 0, y: h),
        ]
        var output: [CGPoint] = []
        func signedDist(_ pt: CGPoint) -> CGFloat {
            (pt.x - p0.x) * n.x + (pt.y - p0.y) * n.y
        }
        for i in 0..<rectPts.count {
            let cur = rectPts[i]
            let prev = rectPts[(i + rectPts.count - 1) % rectPts.count]
            let dCur = signedDist(cur)
            let dPrev = signedDist(prev)
            if dCur >= 0 {
                if dPrev < 0 {
                    let t = dPrev / (dPrev - dCur)
                    output.append(CGPoint(x: prev.x + t * (cur.x - prev.x), y: prev.y + t * (cur.y - prev.y)))
                }
                output.append(cur)
            } else if dPrev >= 0 {
                let t = dPrev / (dPrev - dCur)
                output.append(CGPoint(x: prev.x + t * (cur.x - prev.x), y: prev.y + t * (cur.y - prev.y)))
            }
        }
        return output
    }

    // MARK: - 3D Cylindrical Curl & Reflected Corner Flap Canvas

    private func realisticCurlCanvas(width w: CGFloat, height h: CGFloat) -> some View {
        Canvas { ctx, size in
            let line = creaseLine(width: size.width, height: size.height)
            let p = min(max(peelProgress, 0), 1.12)
            let lift = sin(min(p, 1.0) * .pi)
            let shadowSpan: CGFloat = (isCompact ? 18 : 28) * (0.4 + 0.6 * lift)

            let midCrease = CGPoint(x: (line.p0.x + line.p1.x) * 0.5, y: (line.p0.y + line.p1.y) * 0.5)

            // 1. Ambient cast shadow onto the newly revealed card surface to the right of crease
            var rightShadow = Path()
            rightShadow.move(to: line.p0)
            rightShadow.addLine(to: CGPoint(x: line.p0.x + line.normal.x * shadowSpan, y: line.p0.y + line.normal.y * shadowSpan))
            rightShadow.addLine(to: CGPoint(x: line.p1.x + line.normal.x * shadowSpan, y: line.p1.y + line.normal.y * shadowSpan))
            rightShadow.addLine(to: line.p1)
            rightShadow.closeSubpath()

            ctx.fill(
                rightShadow,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color.black.opacity(0.32 * Double(0.45 + 0.55 * lift)), location: 0.0),
                        .init(color: Color.black.opacity(0.10 * Double(lift)), location: 0.45),
                        .init(color: Color.black.opacity(0.0), location: 1.0),
                    ]),
                    startPoint: midCrease,
                    endPoint: CGPoint(x: midCrease.x + line.normal.x * shadowSpan, y: midCrease.y + line.normal.y * shadowSpan)
                )
            )

            // 2. Mathematically exact reflected peeled-back plastic corner polygon
            let peeledPoly = peeledRightHalfPolygon(width: size.width, height: size.height, p0: line.p0, normal: line.normal)
            guard peeledPoly.count >= 3 else { return }

            let reflectedPoly = peeledPoly.map { pt -> CGPoint in
                let r = reflectPoint(pt, across: line.p0, normal: line.normal)
                // Gentle cylindrical lift perspective bulge perpendicular to fold
                let dist = abs((pt.x - line.p0.x) * line.normal.x + (pt.y - line.p0.y) * line.normal.y)
                let curlSqueeze = 1.0 - min(dist / max(size.width, 1), 0.35) * 0.16
                return CGPoint(
                    x: line.p0.x + (r.x - line.p0.x) * curlSqueeze,
                    y: r.y - lift * min(dist * 0.06, 8)
                )
            }

            var flapPath = Path()
            flapPath.move(to: reflectedPoly[0])
            for pt in reflectedPoly.dropFirst() {
                flapPath.addLine(to: pt)
            }
            flapPath.closeSubpath()

            // Measure furthest reflected point distance for realistic cylindrical roll gradient
            let maxBackDist = max(
                reflectedPoly.map { abs(($0.x - line.p0.x) * line.normal.x + ($0.y - line.p0.y) * line.normal.y) }.max() ?? 30,
                22
            )
            let gradFar = CGPoint(
                x: midCrease.x - line.normal.x * maxBackDist,
                y: midCrease.y - line.normal.y * maxBackDist
            )

            // Cylindrical PET back-face reflection: dark inner bend -> bright white glossy cylinder -> milky translucent tail
            let cylinderGrad = Gradient(stops: [
                .init(color: Color.black.opacity(0.22), location: 0.0),
                .init(color: Color.white.opacity(0.96), location: 0.09),
                .init(color: Color(red: 0.90, green: 0.95, blue: 1.0).opacity(0.76), location: 0.24),
                .init(color: Color.white.opacity(0.42), location: 0.56),
                .init(color: Color.white.opacity(0.68), location: 0.88),
                .init(color: Color.white.opacity(0.32), location: 1.0),
            ])

            // Subtle under-flap drop shadow onto unpeeled film
            ctx.drawLayer { layer in
                layer.addFilter(.shadow(color: Color.black.opacity(0.22), radius: 7, x: -3, y: 4))
                layer.fill(flapPath, with: .linearGradient(cylinderGrad, startPoint: midCrease, endPoint: gradFar))
            }

            // Crisp specular plastic edge rim around peeled-back sheet
            ctx.stroke(flapPath, with: .color(Color.white.opacity(0.84)), lineWidth: 1.15)

            // 3. Sharp bright specular cylinder highlight right along the bending ridge
            var ridge = Path()
            ridge.move(to: line.p0)
            ridge.addLine(to: line.p1)
            ctx.stroke(ridge, with: .color(Color.white.opacity(0.95)), lineWidth: 2.0)
        }
    }

    // MARK: - Translucent Embossed PET Pull Tab ("拉耳")

    private var petPullTab: some View {
        ZStack {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Color.white.opacity(0.55)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.92), lineWidth: 1))
                .shadow(color: .black.opacity(0.18), radius: 4, x: 1, y: 1)

            HStack(spacing: 1.5) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.black.opacity(0.30))
                        .frame(width: 1.2, height: isCompact ? 8 : 11)
                }
            }
        }
        .frame(width: isCompact ? 13 : 16, height: isCompact ? 24 : 32)
    }
}
