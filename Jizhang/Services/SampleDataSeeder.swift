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

    static func makeSampleSnapshot(referenceDate: Date = Date()) -> LedgerSnapshot {
        let cal = Calendar.current
        let today = cal.startOfDay(for: referenceDate)

        func dayOffset(_ days: Int, hour: Int = 12, minute: Int = 0) -> Date {
            let d = cal.date(byAdding: .day, value: days, to: today) ?? today
            return cal.date(bySettingHour: hour, minute: minute, second: 0, of: d) ?? d
        }

        // 7 Accounts matching the video's iconic Apple Wallet stack
        let cmb = Account(
            name: "招商银行", kind: .debit, last4: "3321", currency: .cny,
            balance: 23_486.20, brandID: "cmb",
            primaryHex: "#D96674", secondaryHex: "#A62639",
            countsTowardNetWorth: true, isLightCardText: true, sortOrder: 0
        )
        let icbc = Account(
            name: "工行信用卡", kind: .credit, last4: "8806", currency: .cny,
            balance: -16_420.00, brandID: "icbc",
            primaryHex: "#6C6E76", secondaryHex: "#3C3E44",
            countsTowardNetWorth: true, isLightCardText: true, sortOrder: 1
        )
        let alipay = Account(
            name: "支付宝", kind: .wallet, last4: "", currency: .cny,
            balance: 1_842.60, brandID: "alipay",
            primaryHex: "#61A5FA", secondaryHex: "#2E6BE6",
            countsTowardNetWorth: true, isLightCardText: true, sortOrder: 2
        )
        let wechat = Account(
            name: "微信", kind: .wallet, last4: "", currency: .cny,
            balance: 928.50, brandID: "wechat",
            primaryHex: "#5AD68A", secondaryHex: "#29A35B",
            countsTowardNetWorth: true, isLightCardText: true, sortOrder: 3
        )
        let plasma = Account(
            name: "Plasma 卡", kind: .virtualCard, last4: "0427", currency: .usd,
            balance: 69.05, brandID: "plasma",
            primaryHex: "#7A7FE0", secondaryHex: "#464CB5",
            countsTowardNetWorth: true, isLightCardText: true, sortOrder: 4
        )
        let usApple = Account(
            name: "美国区", kind: .storeCredit, last4: "", currency: .usd,
            balance: 24.50, brandID: "appstore",
            primaryHex: "#DCE7FA", secondaryHex: "#BACDF2",
            countsTowardNetWorth: false, isLightCardText: false, sortOrder: 5
        )
        let trApple = Account(
            name: "土耳其区", kind: .storeCredit, last4: "", currency: .tryLira,
            balance: 15.00, brandID: "appstore",
            primaryHex: "#F3EDF7", secondaryHex: "#DDE3F5",
            countsTowardNetWorth: false, isLightCardText: false, sortOrder: 6
        )

        let accounts = [cmb, icbc, alipay, wechat, plasma, usApple, trApple]

        // Recurring Bills (mirroring video's Claude, Telegram, Gemini, Firecrawl, Cloudflare, iCloud+, ChatGPT, GitHub, YouTube, X, 1Password, Telecom, Mobile)
        func pastMonthsLogs(count: Int, amount: Double, currency: CurrencyCode, anchor: Date) -> [BillPaymentLog] {
            (1...count).reversed().compactMap { offset in
                guard let d = cal.date(byAdding: .month, value: -offset, to: anchor) else { return nil }
                return BillPaymentLog(date: d, amount: amount, currency: currency, statusLabel: "已扣")
            }
        }

        let claudeDue = dayOffset(3, hour: 9, minute: 0)
        let tgDue = dayOffset(13, hour: 9, minute: 0)
        let gemDue = dayOffset(16, hour: 9, minute: 0)
        let firecrawlDue = dayOffset(17, hour: 9, minute: 0)
        let cfDue = dayOffset(18, hour: 9, minute: 0)
        let icloudDue = dayOffset(19, hour: 9, minute: 0)
        let gptDue = dayOffset(21, hour: 9, minute: 0)
        let ghDue = dayOffset(22, hour: 9, minute: 0)
        let xDue = dayOffset(28, hour: 9, minute: 0)
        let ytDue = dayOffset(30, hour: 9, minute: 0)
        let onepassDue = dayOffset(35, hour: 9, minute: 0)
        let telecomDue = dayOffset(25, hour: 9, minute: 0)

        let bills: [RecurringBill] = [
            RecurringBill(
                name: "Claude Max 5x", subtitle: "主力开发账号", brandID: "claude",
                amount: 124.99, currency: .usd, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -6, to: claudeDue) ?? today,
                nextDueDate: claudeDue, accountID: plasma.id, categoryID: "ai",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#C76342",
                paidHistory: pastMonthsLogs(count: 6, amount: 124.99, currency: .usd, anchor: claudeDue)
            ),
            RecurringBill(
                name: "Telegram Premium", subtitle: "@main", brandID: "telegram",
                amount: 4.99, currency: .usd, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -8, to: tgDue) ?? today,
                nextDueDate: tgDue, accountID: usApple.id, categoryID: "sub",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#2799D6",
                paidHistory: pastMonthsLogs(count: 5, amount: 4.99, currency: .usd, anchor: tgDue)
            ),
            RecurringBill(
                name: "Google AI Pro", subtitle: "2TB + Gemini", brandID: "gemini",
                amount: 19.99, currency: .usd, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -4, to: gemDue) ?? today,
                nextDueDate: gemDue, accountID: plasma.id, categoryID: "ai",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#6D7BE8",
                paidHistory: pastMonthsLogs(count: 4, amount: 19.99, currency: .usd, anchor: gemDue)
            ),
            RecurringBill(
                name: "Firecrawl Hobby", subtitle: "爬虫 API", brandID: "firecrawl",
                amount: 16.00, currency: .usd, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -2, to: firecrawlDue) ?? today,
                nextDueDate: firecrawlDue, accountID: plasma.id, categoryID: "sub",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#E6521F",
                paidHistory: pastMonthsLogs(count: 2, amount: 16.0, currency: .usd, anchor: firecrawlDue)
            ),
            RecurringBill(
                name: "Workers Paid", subtitle: "Cloudflare 边缘部署", brandID: "cloudflare",
                amount: 5.00, currency: .usd, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -5, to: cfDue) ?? today,
                nextDueDate: cfDue, accountID: plasma.id, categoryID: "sub",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#E87121",
                paidHistory: pastMonthsLogs(count: 4, amount: 5.0, currency: .usd, anchor: cfDue)
            ),
            RecurringBill(
                name: "iCloud+ 2TB", subtitle: "全家照片备份", brandID: "icloud",
                amount: 68.00, currency: .cny, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -12, to: icloudDue) ?? today,
                nextDueDate: icloudDue, accountID: cmb.id, categoryID: "sub",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#3182CE",
                paidHistory: pastMonthsLogs(count: 6, amount: 68.0, currency: .cny, anchor: icloudDue)
            ),
            RecurringBill(
                name: "ChatGPT Plus", subtitle: "主力 Plus", brandID: "chatgpt",
                amount: 20.00, currency: .usd, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -9, to: gptDue) ?? today,
                nextDueDate: gptDue, accountID: plasma.id, categoryID: "ai",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#1F7A63",
                paidHistory: pastMonthsLogs(count: 6, amount: 20.0, currency: .usd, anchor: gptDue)
            ),
            RecurringBill(
                name: "GitHub Copilot", subtitle: "个人开发", brandID: "github",
                amount: 10.00, currency: .usd, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -6, to: ghDue) ?? today,
                nextDueDate: ghDue, accountID: plasma.id, categoryID: "sub",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#24292F",
                paidHistory: pastMonthsLogs(count: 5, amount: 10.0, currency: .usd, anchor: ghDue)
            ),
            RecurringBill(
                name: "X 订阅", subtitle: "@curated", brandID: "x",
                amount: 19.40, currency: .tryLira, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -5, to: xDue) ?? today,
                nextDueDate: xDue, accountID: trApple.id, categoryID: "sub",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#3A3E47",
                paidHistory: pastMonthsLogs(count: 5, amount: 19.40, currency: .tryLira, anchor: xDue)
            ),
            RecurringBill(
                name: "YouTube Premium", subtitle: "美区个人", brandID: "youtube",
                amount: 13.99, currency: .usd, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -7, to: ytDue) ?? today,
                nextDueDate: ytDue, accountID: usApple.id, categoryID: "ent",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#C93535",
                paidHistory: pastMonthsLogs(count: 5, amount: 13.99, currency: .usd, anchor: ytDue)
            ),
            RecurringBill(
                name: "1Password 个人", subtitle: "年付密码库", brandID: "1password",
                amount: 35.88, currency: .usd, cycle: .yearly,
                startDate: cal.date(byAdding: .year, value: -1, to: onepassDue) ?? today,
                nextDueDate: onepassDue, accountID: plasma.id, categoryID: "sub",
                status: .active, autoRecord: true, remindDaysBefore: 3, accentHex: "#246BCE",
                paidHistory: [BillPaymentLog(date: cal.date(byAdding: .year, value: -1, to: onepassDue) ?? today, amount: 35.88, currency: .usd)]
            ),
            RecurringBill(
                name: "中国电信宽带", subtitle: "千兆光纤", brandID: "chinatelecom",
                amount: 102.00, currency: .cny, cycle: .monthly,
                startDate: cal.date(byAdding: .month, value: -10, to: telecomDue) ?? today,
                nextDueDate: telecomDue, accountID: alipay.id, categoryID: "comm",
                status: .active, autoRecord: true, remindDaysBefore: 1, accentHex: "#1D68C4",
                paidHistory: pastMonthsLogs(count: 4, amount: 102.0, currency: .cny, anchor: telecomDue)
            ),
        ]

        // Transactions (today + this month + past 5 months for rich 6-month charts & MoM comparison)
        var txs: [TransactionRecord] = [
            // Today (4 items totaling ¥57.00 — exact match!)
            TransactionRecord(kind: .expense, amount: 12.90, currency: .cny, date: dayOffset(0, hour: 14, minute: 40), categoryID: "coffee", accountID: alipay.id, title: "瑞幸咖啡", merchantName: "瑞幸咖啡", brandID: "luckin", note: "生椰拿铁"),
            TransactionRecord(kind: .expense, amount: 27.40, currency: .cny, date: dayOffset(0, hour: 12, minute: 24), categoryID: "food", accountID: wechat.id, title: "午饭", merchantName: "美团", brandID: "meituan", note: "黄焖鸡米饭"),
            TransactionRecord(kind: .expense, amount: 4.00, currency: .cny, date: dayOffset(0, hour: 8, minute: 24), categoryID: "traffic", accountID: alipay.id, title: "地铁", merchantName: "地铁", note: "早高峰通勤"),
            TransactionRecord(kind: .expense, amount: 12.70, currency: .cny, date: dayOffset(0, hour: 7, minute: 46), categoryID: "food", accountID: wechat.id, title: "煎饼果子", merchantName: "早餐摊", note: "加烤肠"),

            // Recent days this month
            TransactionRecord(kind: .expense, amount: 84.10, currency: .cny, date: dayOffset(-1, hour: 21, minute: 17), categoryID: "shop", accountID: alipay.id, title: "淘宝", merchantName: "淘宝", brandID: "taobao", note: "数据线与手机壳"),
            TransactionRecord(kind: .expense, amount: 473.90, currency: .cny, date: dayOffset(-1, hour: 16, minute: 30), categoryID: "daily", accountID: cmb.id, title: "山姆会员商店", merchantName: "山姆会员商店", brandID: "sams", note: "周末大采购"),
            TransactionRecord(kind: .expense, amount: 245.80, currency: .cny, date: dayOffset(-2, hour: 19, minute: 40), categoryID: "food", accountID: icbc.id, title: "海底捞", merchantName: "海底捞", brandID: "haidilao", note: "朋友聚餐"),
            TransactionRecord(kind: .expense, amount: 76.50, currency: .cny, date: dayOffset(-2, hour: 11, minute: 20), categoryID: "daily", accountID: alipay.id, title: "盒马", merchantName: "盒马", brandID: "hema", note: "水果酸奶"),
            TransactionRecord(kind: .expense, amount: 68.30, currency: .cny, date: dayOffset(-3, hour: 18, minute: 15), categoryID: "daily", accountID: alipay.id, title: "盒马", merchantName: "盒马", brandID: "hema", note: "鲜牛奶与面包"),
            TransactionRecord(kind: .expense, amount: 160.00, currency: .cny, date: dayOffset(-3, hour: 9, minute: 0), categoryID: "comm", accountID: alipay.id, title: "中国电信宽带 + 话费", merchantName: "中国电信", brandID: "chinatelecom", note: "自动扣款", isAutoCharged: true),
            TransactionRecord(kind: .expense, amount: 34.50, currency: .cny, date: dayOffset(-4, hour: 13, minute: 10), categoryID: "food", accountID: wechat.id, title: "美团外卖", merchantName: "美团", brandID: "meituan", note: "轻食沙拉"),
            TransactionRecord(kind: .expense, amount: 38.00, currency: .cny, date: dayOffset(-4, hour: 15, minute: 22), categoryID: "coffee", accountID: wechat.id, title: "星巴克", merchantName: "星巴克", brandID: "starbucks", note: "美式"),
            TransactionRecord(kind: .expense, amount: 70.20, currency: .cny, date: dayOffset(-5, hour: 20, minute: 5), categoryID: "shop", accountID: icbc.id, title: "淘宝百货", merchantName: "淘宝", brandID: "taobao", note: "收纳盒"),
            TransactionRecord(kind: .expense, amount: 45.90, currency: .cny, date: dayOffset(-5, hour: 19, minute: 0), categoryID: "sport", accountID: wechat.id, title: "羽毛球馆", merchantName: "羽毛球馆", note: "场地费 AA"),
            TransactionRecord(kind: .expense, amount: 123.37, currency: .cny, date: dayOffset(-6, hour: 10, minute: 0), categoryID: "ent", accountID: cmb.id, title: "电影与演出", merchantName: "猫眼电影", note: "IMAX 电影票"),
            TransactionRecord(kind: .expense, amount: 72.60, currency: .cny, date: dayOffset(-6, hour: 8, minute: 40), categoryID: "traffic", accountID: alipay.id, title: "打车通勤", merchantName: "滴滴出行", note: "雨天打车"),
            TransactionRecord(kind: .expense, amount: 286.30, currency: .cny, date: dayOffset(-6, hour: 12, minute: 30), categoryID: "food", accountID: cmb.id, title: "日料自助", merchantName: "美团", brandID: "meituan", note: "周末加餐"),
            TransactionRecord(kind: .expense, amount: 19.40, currency: .tryLira, date: dayOffset(-3, hour: 9, minute: 0), categoryID: "sub", accountID: trApple.id, title: "X 订阅 · @curated", merchantName: "X", brandID: "x", note: "自动扣款", recurringBillID: bills.first(where: { $0.brandID == "x" })?.id, isAutoCharged: true),

            // Monthly salary income
            TransactionRecord(kind: .income, amount: 18_600.00, currency: .cny, date: dayOffset(-5, hour: 10, minute: 0), categoryID: "salary", accountID: cmb.id, title: "月度工资", merchantName: "招商银行代发", brandID: "cmb", note: "工资入账"),
        ]

        // Historical 5 months (for crisp 6-month grouped chart & last-month comparison)
        let historicalExpenses: [Double] = [11_200, 14_850, 13_920, 13_680, 12_940]
        let historicalIncomes: [Double] = [18_200, 19_500, 21_000, 18_600, 18_600]
        for (idx, exp) in historicalExpenses.enumerated() {
            let monthsAgo = 5 - idx
            if let monthDate = cal.date(byAdding: .month, value: -monthsAgo, to: today) {
                let d1 = cal.date(byAdding: .day, value: -2, to: monthDate) ?? monthDate
                let d2 = cal.date(byAdding: .day, value: 1, to: monthDate) ?? monthDate
                let d3 = cal.date(byAdding: .day, value: 4, to: monthDate) ?? monthDate
                txs.append(TransactionRecord(kind: .expense, amount: exp * 0.42, currency: .cny, date: d1, categoryID: "food", accountID: cmb.id, title: "月度餐饮汇总", merchantName: "美团", brandID: "meituan"))
                txs.append(TransactionRecord(kind: .expense, amount: exp * 0.35, currency: .cny, date: d2, categoryID: "daily", accountID: icbc.id, title: "商超日用采买", merchantName: "山姆会员商店", brandID: "sams"))
                txs.append(TransactionRecord(kind: .expense, amount: exp * 0.23, currency: .cny, date: d3, categoryID: "sub", accountID: plasma.id, title: "订阅与数码", merchantName: "Claude", brandID: "claude", isAutoCharged: true))
                txs.append(TransactionRecord(kind: .income, amount: historicalIncomes[idx], currency: .cny, date: d1, categoryID: "salary", accountID: cmb.id, title: "月度工资", merchantName: "招商银行", brandID: "cmb"))
                // Also add past X subscription log on trApple so its account history has stamped items
                txs.append(TransactionRecord(kind: .expense, amount: 19.40, currency: .tryLira, date: d2, categoryID: "sub", accountID: trApple.id, title: "X 订阅 · @curated", merchantName: "X", brandID: "x", isAutoCharged: true))
            }
        }

        // Quick Log Templates
        let quickLogs: [QuickLogTemplate] = [
            QuickLogTemplate(name: "矿泉水", amount: 2.00, categoryID: "coffee", accountID: alipay.id, merchantName: nil, brandID: nil),
            QuickLogTemplate(name: "干脆面", amount: 2.00, categoryID: "food", accountID: wechat.id, merchantName: nil, brandID: nil),
            QuickLogTemplate(name: "瑞幸生椰", amount: 12.90, categoryID: "coffee", accountID: alipay.id, merchantName: "瑞幸咖啡", brandID: "luckin"),
            QuickLogTemplate(name: "早晚地铁", amount: 4.00, categoryID: "traffic", accountID: alipay.id, merchantName: nil, brandID: nil),
        ]

        return LedgerSnapshot(
            version: 1,
            exportedAt: referenceDate,
            accounts: accounts,
            categories: defaultCategories,
            transactions: txs.sorted { $0.date > $1.date },
            recurringBills: bills,
            quickLogs: quickLogs,
            exchangeRates: defaultExchangeRates(),
            ratesUpdatedAt: referenceDate,
            settings: AppSettings()
        )
    }

    static func makeEmptySnapshot() -> LedgerSnapshot {
        LedgerSnapshot(
            version: 1,
            exportedAt: Date(),
            accounts: [],
            categories: defaultCategories,
            transactions: [],
            recurringBills: [],
            quickLogs: [
                QuickLogTemplate(name: "矿泉水", amount: 2.00, categoryID: "coffee", accountID: nil),
                QuickLogTemplate(name: "干脆面", amount: 2.00, categoryID: "food", accountID: nil),
            ],
            exchangeRates: defaultExchangeRates(),
            ratesUpdatedAt: Date(),
            settings: AppSettings()
        )
    }
}
