import SwiftUI

// MARK: - Ticket Stub Shape (Semicircular Left & Right Notches)

struct TicketStubShape: Shape {
    var cornerRadius: CGFloat = 26
    var notchRadius: CGFloat = 10
    var notchYRatio: CGFloat = 0.56

    func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, rect.width / 2, rect.height / 2)
        let ny = rect.minY + rect.height * notchYRatio
        let nr = min(notchRadius, rect.height * 0.25)

        var path = Path()
        path.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.minY + r),
            radius: r, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false
        )

        // Right edge with inward semicircle notch
        path.addLine(to: CGPoint(x: rect.maxX, y: ny - nr))
        path.addArc(
            center: CGPoint(x: rect.maxX, y: ny),
            radius: nr, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        path.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.maxY - r),
            radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false
        )

        // Bottom edge
        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.maxY - r),
            radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false
        )

        // Left edge with inward semicircle notch
        path.addLine(to: CGPoint(x: rect.minX, y: ny + nr))
        path.addArc(
            center: CGPoint(x: rect.minX, y: ny),
            radius: nr, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: true
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.minY + r),
            radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Sawtooth Bottom Edge (Quick Add Receipt Header)

struct SawtoothBottomShape: Shape {
    var toothWidth: CGFloat = 14
    var toothHeight: CGFloat = 7

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - toothHeight))

        let count = max(Int(rect.width / toothWidth), 8)
        let actualW = rect.width / CGFloat(count)
        for i in stride(from: count - 1, through: 0, by: -1) {
            let xMid = rect.minX + (CGFloat(i) + 0.5) * actualW
            let xLeft = rect.minX + CGFloat(i) * actualW
            path.addLine(to: CGPoint(x: xMid, y: rect.maxY))
            path.addLine(to: CGPoint(x: xLeft, y: rect.maxY - toothHeight))
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Vertical Serrated Edge Shapes (Horizontal Torn-Off Stub Row)

struct SerratedRightEdgeShape: Shape {
    var cornerRadius: CGFloat = 20
    var toothHeight: CGFloat = 9
    var toothDepth: CGFloat = 4.5

    func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, rect.height / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - toothDepth, y: rect.minY))

        let count = max(Int(rect.height / toothHeight), 4)
        let step = rect.height / CGFloat(count)
        for i in 0..<count {
            let yMid = rect.minY + (CGFloat(i) + 0.5) * step
            let yEnd = rect.minY + CGFloat(i + 1) * step
            path.addLine(to: CGPoint(x: rect.maxX, y: yMid))
            path.addLine(to: CGPoint(x: rect.maxX - toothDepth, y: yEnd))
        }

        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        path.addArc(center: CGPoint(x: rect.minX + r, y: rect.maxY - r), radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.closeSubpath()
        return path
    }
}

struct SerratedLeftEdgeShape: Shape {
    var cornerRadius: CGFloat = 20
    var toothHeight: CGFloat = 9
    var toothDepth: CGFloat = 4.5

    func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, rect.height / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + toothDepth, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addArc(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), radius: r, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        path.addArc(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r), radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: rect.minX + toothDepth, y: rect.maxY))

        let count = max(Int(rect.height / toothHeight), 4)
        let step = rect.height / CGFloat(count)
        for i in stride(from: count - 1, through: 0, by: -1) {
            let yMid = rect.minY + (CGFloat(i) + 0.5) * step
            let yTop = rect.minY + CGFloat(i) * step
            path.addLine(to: CGPoint(x: rect.minX, y: yMid))
            path.addLine(to: CGPoint(x: rect.minX + toothDepth, y: yTop))
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Dashed Perforation Line

struct DashedDividerLine: View {
    var color: Color = Color.gray.opacity(0.28)

    var body: some View {
        GeometryReader { geo in
            Path { path in
                path.move(to: CGPoint(x: 0, y: geo.size.height / 2))
                path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height / 2))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [5, 5]))
        }
        .frame(height: 2)
    }
}
