import Foundation
import UserNotifications

// MARK: - Local Offline Ledger Assistant

enum LocalAssistantEngine {
    static func answer(question: String, store: LedgerStore) -> String {
        let q = question.lowercased()
        let now = Date()
        let cal = Calendar.current
        let monthNum = cal.component(.month, from: now)

        let spent = store.monthlyExpense(for: now)
        let income = store.monthlyIncome(for: now)
        let net = income - spent
        let count = store.monthlyTransactionCount(for: now)
        let rem = store.remainingRecurringTotal(inMonthOf: now)
        let budget = store.budgetMetrics(for: now)

        if q.contains("预算") || q.contains("还能花") || q.contains("剩多少") {
            let pct = Int((budget.ratio * 100).rounded())
            return """
            \(monthNum)月预算 \(store.formatAmount(store.settings.monthlyBudget, forceVisible: true))，已花 \(pct)%（\(store.formatAmount(budget.spent, forceVisible: true))）。
            目前还剩 \(store.formatAmount(budget.remaining, forceVisible: true))，平均每天可花 \(store.formatAmount(budget.dailyAllowance, forceVisible: true))。
            月底前还有 \(rem.count) 笔周期账单待扣，合计约 \(store.formatAmount(rem.amount, forceVisible: true))。
            """
        }

        if q.contains("花在哪") || q.contains("分类") || q.contains("最多") || q.contains("排行") {
            let cats = store.categoryBreakdown(for: now, isYearly: false).prefix(4)
            if cats.isEmpty {
                return "\(monthNum)月暂时还没有支出记录。"
            }
            let lines = cats.map { item in
                "· \(item.category.name)：\(store.formatAmount(item.amount, forceVisible: true))（\(Int((item.percentage * 100).rounded()))%，\(item.count) 笔）"
            }.joined(separator: "\n")
            return "\(monthNum)月主要花在这些分类：\n\(lines)"
        }

        if q.contains("订阅") || q.contains("周期") || q.contains("账单") || q.contains("缺口") {
            let active = store.activeRecurringBills
            let shortfall = store.allAccountShortfalls()
            var msg = "当前共有 \(active.count) 个在扣周期账单，折合每月固定支出约 \(store.formatAmount(store.monthlyFixedRecurringTotal, forceVisible: true))（一年约 \(store.formatAmount(store.monthlyFixedRecurringTotal * 12, forceVisible: true))）。"
            if !shortfall.shortAccounts.isEmpty {
                let names = shortfall.shortAccounts.map(\.account.name).joined(separator: "、")
                msg += "\n注意：\(names) 余额不足以覆盖后续扣款，总缺口约 \(store.formatAmount(shortfall.totalGapBase, forceVisible: true))。"
            } else {
                msg += "\n所有绑卡账户余额均充足。"
            }
            return msg
        }

        if q.contains("资产") || q.contains("钱包") || q.contains("余额") {
            let nw = store.netWorth(in: store.settings.baseCurrency)
            let accLines = store.accounts.prefix(5).map {
                "· \($0.name)：\(store.formatAmount($0.balance, currency: $0.currency, forceVisible: true))"
            }.joined(separator: "\n")
            return "当前净资产 \(store.formatAmount(nw, forceVisible: true))（共 \(store.accounts.count) 个账户）：\n\(accLines)"
        }

        // Keyword search across transactions (e.g., 咖啡, 外卖, 瑞幸, 山姆, 淘宝)
        let keywordMatches = store.transactions.filter { tx in
            let hay = "\(tx.title) \(tx.merchantName ?? "") \(tx.note) \(store.category(for: tx.categoryID).name)".lowercased()
            let tokens = ["咖啡", "外卖", "地铁", "打车", "瑞幸", "星巴克", "山姆", "海底捞", "盒马", "美团", "淘宝", "claude", "chatgpt", "餐饮", "购物"]
            for tok in tokens where q.contains(tok) {
                if hay.contains(tok) { return true }
            }
            return false
        }

        if !keywordMatches.isEmpty {
            let total = keywordMatches.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }
            return "在账本里找到 \(keywordMatches.count) 笔相关记录，累计 \(store.formatAmount(total, forceVisible: true))。最近一笔是「\(keywordMatches[0].title)」\(store.formatAmount(keywordMatches[0].amount, currency: keywordMatches[0].currency, forceVisible: true))。"
        }

        // Default monthly overview answer (matches video frame 01:09!)
        return """
        \(monthNum)月已记 \(count) 笔：支出 \(store.formatAmount(spent, forceVisible: true))，收入 \(store.formatAmount(income, forceVisible: true))，结余 \(store.formatAmount(net, forceVisible: true))。
        月底前还有 \(rem.count) 个周期账单，约 \(store.formatAmount(rem.amount, forceVisible: true))。
        """
    }

    static func ledgerSummaryContext(store: LedgerStore) -> String {
        let now = Date()
        let cats = store.categoryBreakdown(for: now, isYearly: false)
            .prefix(6)
            .map { "\($0.category.name): \(String(format: "%.2f", $0.amount))" }
            .joined(separator: ", ")
        let bills = store.activeRecurringBills
            .prefix(10)
            .map { "\($0.name)(\($0.currency.symbol)\($0.amount)/\($0.cycle.rawValue))" }
            .joined(separator: ", ")
        return """
        本位币: \(store.settings.baseCurrency.rawValue)
        本月支出: \(String(format: "%.2f", store.monthlyExpense(for: now)))
        本月收入: \(String(format: "%.2f", store.monthlyIncome(for: now)))
        月度预算: \(String(format: "%.2f", store.settings.monthlyBudget))
        净资产: \(String(format: "%.2f", store.netWorth(in: store.settings.baseCurrency)))
        分类支出: \(cats)
        在扣周期账单: \(bills)
        """
    }
}

// MARK: - Optional Gemini API Client

enum GeminiAssistantClient {
    static let availableModels: [(id: String, name: String, desc: String)] = [
        ("gemini-2.5-flash", "Gemini 2.5 Flash", "速度快、性价比高，适合日常账本问答"),
        ("gemini-2.5-pro", "Gemini 2.5 Pro", "深度推理，适合复杂消费趋势分析"),
        ("gemini-2.0-flash-lite", "Gemini 2.0 Flash-Lite", "极速轻量，回答简单查询"),
    ]

    static func ask(apiKey: String, model: String, ledgerContext: String, question: String) async -> String {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(apiKey)") else {
            return "API 地址无效，请检查模型配置。"
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 20

        let systemPrompt = "你是用户的私人记账助手，请仅基于下面提供的脱敏账本摘要，用简洁自然的中文回答问题，不要编造不存在的数据。\n\n\(ledgerContext)"
        let payload: [String: Any] = [
            "contents": [
                ["role": "user", "parts": [["text": "\(systemPrompt)\n\n用户问题：\(question)"]]]
            ]
        ]

        guard let body = try? JSONSerialization.data(withJSONObject: payload) else {
            return "请求序列化失败。"
        }
        request.httpBody = body

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return "Gemini 接口返回异常，请检查 API Key 或网络代理设置。"
            }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let candidates = json["candidates"] as? [[String: Any]],
               let content = candidates.first?["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]],
               let text = parts.first?["text"] as? String {
                return text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return "未解析到有效回答。"
        } catch {
            return "网络请求失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - Exchange Rate Service

enum ExchangeRateService {
    static func fetchLatestRatesToCNY(fallback: [String: Double]) async -> [String: Double] {
        var result = fallback
        // 1. Fetch fiat rates via open.er-api.com (free, no key)
        if let url = URL(string: "https://open.er-api.com/v6/latest/CNY") {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let rates = json["rates"] as? [String: Double] {
                    for code in CurrencyCode.fiatCases where code != .cny {
                        if let cnyToCode = rates[code.rawValue], cnyToCode > 0 {
                            result[code.rawValue] = 1.0 / cnyToCode
                        }
                    }
                    if let usdRate = result["USD"] {
                        result["USDT"] = usdRate
                        result["USDC"] = usdRate
                    }
                }
            } catch {
                // Keep fallback fiat rates
            }
        }

        // 2. Fetch crypto rates via CoinGecko simple price API
        if let cryptoURL = URL(string: "https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum,solana,binancecoin&vs_currencies=cny") {
            do {
                let (data, _) = try await URLSession.shared.data(from: cryptoURL)
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Double]] {
                    if let v = json["bitcoin"]?["cny"] { result["BTC"] = v }
                    if let v = json["ethereum"]?["cny"] { result["ETH"] = v }
                    if let v = json["solana"]?["cny"] { result["SOL"] = v }
                    if let v = json["binancecoin"]?["cny"] { result["BNB"] = v }
                }
            } catch {
                // Keep fallback crypto rates
            }
        }
        return result
    }
}

// MARK: - Local Notification Service

enum NotificationService {
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            return false
        }
    }

    static func rescheduleAll(bills: [RecurringBill], settings: AppSettings) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard settings.reminderEnabled else { return }

        let cal = Calendar.current
        for bill in bills where bill.status == .active {
            guard let triggerDay = cal.date(byAdding: .day, value: -bill.remindDaysBefore, to: bill.nextDueDate) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: triggerDay)
            comps.hour = settings.reminderHour
            comps.minute = settings.reminderMinute

            let content = UNMutableNotificationContent()
            content.title = "账单扣款提醒：\(bill.name)"
            let daysText = bill.remindDaysBefore == 0 ? "今天" : "\(bill.remindDaysBefore) 天后"
            content.body = "\(daysText)将扣款 \(bill.currency.symbol)\(String(format: "%.2f", bill.amount))，请确保付款账户余额充足。"
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let req = UNNotificationRequest(identifier: "bill_\(bill.id.uuidString)", content: content, trigger: trigger)
            center.add(req)
        }
    }

    static func sendTestNotification(sampleBill: RecurringBill?) {
        let center = UNUserNotificationCenter.current()
        Task {
            _ = await requestAuthorization()
            let content = UNMutableNotificationContent()
            if let bill = sampleBill {
                content.title = "明天扣 \(bill.name) · 测试通知"
                content.body = "\(bill.currency.symbol)\(String(format: "%.2f", bill.amount)) · 请检查扣款账户余额是否充足"
            } else {
                content.title = "记账 · 账单提醒测试"
                content.body = "通知权限已正常开启，周期账单到期前会准时提醒你。"
            }
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)
            let req = UNNotificationRequest(identifier: "test_\(UUID().uuidString)", content: content, trigger: trigger)
            try? await center.add(req)
        }
    }
}
