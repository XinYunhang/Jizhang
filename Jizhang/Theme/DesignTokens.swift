import SwiftUI
import UIKit

// MARK: - Hex Color Extension

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 180, 110, 75)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }
}

// MARK: - Design Tokens

enum AppTheme {
    static func pageBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: "#0D0D0F") : Color(hex: "#F5F4F8")
    }

    static func cardSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: "#19191D") : Color.white
    }

    static func elevatedSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: "#232329") : Color(hex: "#F2F1F6")
    }

    static func ticketSurface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: "#1E1F24") : Color(hex: "#FCFBF9")
    }

    static func primaryInk(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white : Color(hex: "#18181B")
    }

    static func secondaryInk(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: "#9A9AA3") : Color(hex: "#73737C")
    }

    static let budgetAccent = Color(hex: "#5865D8")
    static let budgetSoftLight = Color(hex: "#E6E4FA")
    static let budgetSoftDark = Color(hex: "#2E3061")
    static let incomeGreen = Color(hex: "#17A34A")
    static let expenseCoral = Color(hex: "#E0463A")
    static let warningOrange = Color(hex: "#D9532F")
    static let stampRed = Color(hex: "#C53030")
}

// MARK: - Reusable Brand Icon View (Real Web-Fetched Asset Icons)

struct BrandIconView: View {
    let brandID: String?
    var fallbackSymbol: String = "tag.fill"
    var fallbackHex: String = "#B86E4B"
    var size: CGFloat = 44
    var cornerRadius: CGFloat? = nil
    var showBorder: Bool = false

    private var resolvedRadius: CGFloat {
        cornerRadius ?? (size * 0.25)
    }

    var body: some View {
        Group {
            if let brandID, UIImage(named: "brand_\(brandID)") != nil {
                Image("brand_\(brandID)")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: resolvedRadius, style: .continuous))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: resolvedRadius, style: .continuous)
                        .fill(Color(hex: fallbackHex))
                    Image(systemName: fallbackSymbol)
                        .font(.system(size: size * 0.44, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: size, height: size)
            }
        }
        .overlay {
            if showBorder {
                RoundedRectangle(cornerRadius: resolvedRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.85), lineWidth: max(1.5, size * 0.04))
            }
        }
    }
}

// MARK: - Tabular Currency Amount Text (Big Integer + Crisp Small Fraction)

struct SplitAmountText: View {
    @Environment(LedgerStore.self) private var store
    let amount: Double
    var currency: CurrencyCode? = nil
    var integerSize: CGFloat = 34
    var fractionSize: CGFloat = 20
    var symbolSize: CGFloat = 22
    var color: Color = .primary
    var forceVisible: Bool = false

    var body: some View {
        let parts = store.splitCurrencyParts(amount, currency: currency, forceVisible: forceVisible)
        HStack(alignment: .firstTextBaseline, spacing: 1) {
            Text(parts.symbol)
                .font(.system(size: symbolSize, weight: .bold, design: .rounded))
            Text(parts.integer)
                .font(.system(size: integerSize, weight: .heavy, design: .rounded))
            if !parts.fraction.isEmpty {
                Text(parts.fraction)
                    .font(.system(size: fractionSize, weight: .bold, design: .rounded))
            }
        }
        .monospacedDigit()
        .foregroundStyle(color)
        .contentTransition(.numericText())
    }
}

// MARK: - Vintage Red Rubber Stamp ("PAID · 已扣")

struct PaidRubberStampView: View {
    let date: Date
    var size: CGFloat = 58

    private var shortDateCode: String {
        let cal = Calendar.current
        let m = cal.component(.month, from: date)
        let d = cal.component(.day, from: date)
        return "\(m).\(d)"
    }

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(AppTheme.stampRed.opacity(0.62), lineWidth: 2.0)
            Circle()
                .inset(by: 4)
                .strokeBorder(AppTheme.stampRed.opacity(0.45), style: StrokeStyle(lineWidth: 1.0, dash: [3, 2]))
            VStack(spacing: 1) {
                Text("PAID · \(shortDateCode)")
                    .font(.system(size: size * 0.145, weight: .bold, design: .monospaced))
                    .tracking(0.4)
                Text("已扣")
                    .font(.system(size: size * 0.28, weight: .black, design: .rounded))
            }
            .foregroundStyle(AppTheme.stampRed.opacity(0.68))
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(-14))
        .allowsHitTesting(false)
    }
}

// MARK: - Diagonal Hatch Pattern

struct DiagonalHatchView: View {
    var color: Color = Color.gray.opacity(0.18)
    var lineWidth: CGFloat = 2
    var spacing: CGFloat = 8

    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            let total = size.width + size.height
            var x: CGFloat = -size.height
            while x < total {
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += spacing
            }
            ctx.stroke(path, with: .color(color), lineWidth: lineWidth)
        }
    }
}
