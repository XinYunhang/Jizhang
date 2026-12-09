import WidgetKit
import SwiftUI
import UIKit

struct JizhangWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSharedSnapshot
}

struct JizhangWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> JizhangWidgetEntry {
        JizhangWidgetEntry(date: Date(), snapshot: WidgetSharedSnapshot.load())
    }

    func getSnapshot(in context: Context, completion: @escaping (JizhangWidgetEntry) -> Void) {
        completion(JizhangWidgetEntry(date: Date(), snapshot: WidgetSharedSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<JizhangWidgetEntry>) -> Void) {
        let now = Date()
        let entry = JizhangWidgetEntry(date: now, snapshot: WidgetSharedSnapshot.load())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct JizhangWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: JizhangWidgetEntry

    private let incomeGreen = Color(red: 23.0 / 255.0, green: 163.0 / 255.0, blue: 74.0 / 255.0)
    private let expenseCoral = Color(red: 224.0 / 255.0, green: 70.0 / 255.0, blue: 58.0 / 255.0)
    private let accentIndigo = Color(red: 88.0 / 255.0, green: 101.0 / 255.0, blue: 216.0 / 255.0)

    private var snap: WidgetSharedSnapshot { entry.snapshot }

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                mediumLayout
            default:
                smallLayout
            }
        }
        .containerBackground(for: .widget) {
            ZStack {
                Color(uiColor: .systemBackground)
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [accentIndigo.opacity(0.22), Color.clear]
                        : [accentIndigo.opacity(0.08), Color.clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    // MARK: - Small Widget

    private var smallLayout: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "ticket.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(accentIndigo)
                Text("\(snap.monthNumber)月净收益")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            Text(formattedNet(snap.monthlyNetIncome))
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(snap.monthlyNetIncome < 0 ? expenseCoral : incomeGreen)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .widgetAccentable()

            Spacer(minLength: 4)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("今日支出")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(formattedAmount(snap.todayExpense))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(snap.todayExpense > 0 ? expenseCoral : .primary)
                }

                HStack {
                    Text("日均余量")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(formattedAmount(snap.safeDailyAllowance))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                }
            }
        }
        .widgetURL(URL(string: "jizhang://add"))
    }

    // MARK: - Medium Widget

    private var mediumLayout: some View {
        HStack(spacing: 14) {
            // Left: Live Ledger Summary
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "ticket.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(accentIndigo)
                    Text("\(snap.monthNumber)月净收益")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                Text(formattedNet(snap.monthlyNetIncome))
                    .font(.system(size: 27, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(snap.monthlyNetIncome < 0 ? expenseCoral : incomeGreen)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .widgetAccentable()

                HStack(spacing: 10) {
                    Text("支 \(formattedAmount(snap.monthlyExpense))")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(expenseCoral)
                    Text("收 \(formattedAmount(snap.monthlyIncome))")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(incomeGreen)
                }

                Spacer(minLength: 2)

                if let billName = snap.nextBillName, let daysLeft = snap.nextBillDaysLeft {
                    HStack(spacing: 4) {
                        Image(systemName: "repeat")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(accentIndigo)
                        Text("\(billName) · \(daysLeft == 0 ? "今日扣款" : "\(daysLeft)天后")")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                } else {
                    Text("今日已花 \(formattedAmount(snap.todayExpense)) · 日均可花 \(formattedAmount(snap.safeDailyAllowance))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Right: One-Tap Deep-Link Actions
            VStack(spacing: 8) {
                Link(destination: URL(string: "jizhang://add")!) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                        Text("记一笔")
                            .font(.system(size: 13.5, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .frame(width: 108, height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(accentIndigo)
                    )
                }

                Link(destination: URL(string: "jizhang://scan")!) {
                    HStack(spacing: 6) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 14, weight: .semibold))
                        Text("AI 识图")
                            .font(.system(size: 13.5, weight: .bold))
                    }
                    .foregroundStyle(colorScheme == .dark ? .white : accentIndigo)
                    .frame(width: 108, height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(accentIndigo.opacity(colorScheme == .dark ? 0.28 : 0.13))
                    )
                }
            }
        }
    }

    // MARK: - Formatting

    private func formattedNet(_ val: Double) -> String {
        if snap.hideAmounts { return "\(snap.currencySymbol)••••" }
        let absStr = formatNumber(abs(val))
        return val < -0.004 ? "-\(snap.currencySymbol)\(absStr)" : "\(snap.currencySymbol)\(absStr)"
    }

    private func formattedAmount(_ val: Double) -> String {
        if snap.hideAmounts { return "\(snap.currencySymbol)••" }
        return "\(snap.currencySymbol)\(formatNumber(abs(val)))"
    }

    private func formatNumber(_ val: Double) -> String {
        if val >= 10_000 {
            return String(format: "%.1fw", val / 10_000.0)
        }
        if abs(val.rounded() - val) < 0.01 {
            return String(format: "%.0f", val)
        }
        return String(format: "%.2f", val)
    }
}

struct JizhangOverviewWidget: Widget {
    let kind: String = "JizhangOverviewWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: JizhangWidgetProvider()) { entry in
            JizhangWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("记账概览")
        .description("随时查看本月净收益、日均预算余量，并一键快速记账或 AI 识图。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct JizhangWidgetBundle: WidgetBundle {
    var body: some Widget {
        JizhangOverviewWidget()
    }
}
