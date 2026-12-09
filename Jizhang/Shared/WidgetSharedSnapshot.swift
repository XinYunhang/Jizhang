import Foundation

/// Lightweight snapshot shared between the main Jizhang app and JizhangWidget via App Group.
struct WidgetSharedSnapshot: Codable {
    static let appGroupID = "group.com.xinyunhang.jizhang"
    static let fileName = "widget_summary_v1.json"

    var updatedAt: Date
    var currencySymbol: String
    var monthNumber: Int
    var monthlyExpense: Double
    var monthlyIncome: Double
    var monthlyNetIncome: Double
    var monthlyBudget: Double
    var safeDailyAllowance: Double
    var todayExpense: Double
    var nextBillName: String?
    var nextBillAmount: Double?
    var nextBillDaysLeft: Int?
    var hideAmounts: Bool

    static var sharedFileURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent(fileName)
    }

    static func save(_ snapshot: WidgetSharedSnapshot) {
        guard let url = sharedFileURL else { return }
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static func load() -> WidgetSharedSnapshot {
        if let url = sharedFileURL,
           let data = try? Data(contentsOf: url),
           let snap = try? JSONDecoder().decode(WidgetSharedSnapshot.self, from: data) {
            return snap
        }
        return WidgetSharedSnapshot(
            updatedAt: Date(),
            currencySymbol: "¥",
            monthNumber: Calendar.current.component(.month, from: Date()),
            monthlyExpense: 0,
            monthlyIncome: 0,
            monthlyNetIncome: 0,
            monthlyBudget: 5000,
            safeDailyAllowance: 166,
            todayExpense: 0,
            nextBillName: nil,
            nextBillAmount: nil,
            nextBillDaysLeft: nil,
            hideAmounts: false
        )
    }
}
