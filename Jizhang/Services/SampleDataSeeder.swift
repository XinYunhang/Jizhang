import Foundation

enum SampleDataSeeder {
    static let defaultCategories: [CategoryItem] = [
        // Expense categories
        CategoryItem(id: "food", name: "餐饮", kind: .expense, sfSymbol: "fork.knife", colorHex: "#E86C1F", sortOrder: 0),
        CategoryItem(id: "coffee", name: "咖啡饮品", kind: .expense, sfSymbol: "cup.and.saucer.fill", colorHex: "#7A523B", sortOrder: 1),
        CategoryItem(id: "traffic", name: "交通", kind: .expense, sfSymbol: "tram.fill", colorHex: "#2F7CF6", sortOrder: 2),
        CategoryItem(id: "shop", name: "购物", kind: .expense, sfSymbol: "bag.fill", colorHex: "#DF3A76", sortOrder: 3),
        CategoryItem(id: "daily", name: "日用", kind: .expense, sfSymbol: "basket.fill", colorHex: "#1E9E63", sortOrder: 4),
        CategoryItem(id: "home", name: "居住", kind: .expense, sfSymbol: "house.fill", colorHex: "#169B95", sortOrder: 5),
        CategoryItem(id: "ent", name: "娱乐", kind: .expense, sfSymbol: "film.fill", colorHex: "#8756E6", sortOrder: 6),
        CategoryItem(id: "sub", name: "订阅", kind: .expense, sfSymbol: "square.grid.2x2.fill", colorHex: "#D96635", sortOrder: 7),
        CategoryItem(id: "ai", name: "AI 工具", kind: .expense, sfSymbol: "sparkles", colorHex: "#C76342", sortOrder: 8),
        CategoryItem(id: "comm", name: "通讯", kind: .expense, sfSymbol: "iphone", colorHex: "#4A66E8", sortOrder: 9),
        CategoryItem(id: "med", name: "医疗", kind: .expense, sfSymbol: "cross.case.fill", colorHex: "#E04848", sortOrder: 10),
        CategoryItem(id: "sport", name: "运动", kind: .expense, sfSymbol: "figure.run", colorHex: "#65A30D", sortOrder: 11),
        // Income categories
        CategoryItem(id: "salary", name: "工资", kind: .income, sfSymbol: "banknote.fill", colorHex: "#16A34A", sortOrder: 0),
        CategoryItem(id: "bonus", name: "奖金", kind: .income, sfSymbol: "gift.fill", colorHex: "#EAB308", sortOrder: 1),
        CategoryItem(id: "invest", name: "理财", kind: .income, sfSymbol: "chart.line.uptrend.xyaxis", colorHex: "#2563EB", sortOrder: 2),
        CategoryItem(id: "refund", name: "退款报销", kind: .income, sfSymbol: "arrow.uturn.backward.circle.fill", colorHex: "#0D9488", sortOrder: 3),
    ]

    static func defaultExchangeRates() -> [String: Double] {
        var dict: [String: Double] = [:]
        for c in CurrencyCode.allCases {
            dict[c.rawValue] = c.defaultRateToCNY
        }
        return dict
    }

    /// 100% empty clean-slate ledger (zero prefilled accounts, transactions, bills, or templates)
    static func makeEmptySnapshot() -> LedgerSnapshot {
        LedgerSnapshot(
            version: 2,
            exportedAt: Date(),
            accounts: [],
            categories: defaultCategories,
            transactions: [],
            recurringBills: [],
            quickLogs: [],
            exchangeRates: defaultExchangeRates(),
            ratesUpdatedAt: Date(),
            settings: AppSettings()
        )
    }
}
