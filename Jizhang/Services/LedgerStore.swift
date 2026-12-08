import Foundation
import SwiftUI
import Observation
import UIKit

// MARK: - Analytics & Forecast Structs

struct TicketDeckItem: Identifiable, Hashable {
    let id: String
    let date: Date
    let dayOffsetFromToday: Int
    let title: String
    let subtitle: String
    let baseAmount: Double
    let originalAmount: Double?
    let originalCurrency: CurrencyCode?
    let countText: String?
    let brandID: String?
    let categorySF: String?
    let accentHex: String
    let isUpcomingBill: Bool
    let recurringBillID: UUID?
    let isEmptyTodayPlaceholder: Bool
}

struct WeeklyBarPoint: Identifiable {
    let id: Int // 0 = Mon .. 6 = Sun
    let label: String
    let spent: Double
    let projected: Double
    let isToday: Bool
}

struct SixMonthPoint: Identifiable {
    let id: String
    let monthDate: Date
    let label: String
    let spent: Double
    let projected: Double
    let income: Double
    let isCurrentMonth: Bool
}

struct CategoryBreakdownPoint: Identifiable {
    let id: String
    let category: CategoryItem
    let amount: Double
    let percentage: Double
    let count: Int
}

struct MerchantRankingItem: Identifiable {
    let id: String
    let name: String
    let brandID: String?
    let accentHex: String
    let amount: Double
    let count: Int
    let shareOfTop: Double
}

struct ForecastStepPoint: Identifiable {
    let id: Int
    let date: Date
    let balance: Double
    let eventLabel: String?
}

struct AccountShortfallInfo {
    let account: Account
    let currentBalance: Double
    let endOfNextMonthBalance: Double
    let firstShortfallDate: Date?
    let firstShortfallBillName: String?
    let shortfallAmountInAccountCurrency: Double
    let shortfallAmountInBaseCurrency: Double
    let nextBillDate: Date?
    let nextBillName: String?
    let forecastPoints: [ForecastStepPoint]

    var isShort: Bool { shortfallAmountInAccountCurrency > 0.001 }
}

// MARK: - Main Store

@Observable
final class LedgerStore {
    var accounts: [Account] = []
    var categories: [CategoryItem] = []
    var transactions: [TransactionRecord] = []
    var recurringBills: [RecurringBill] = []
    var quickLogs: [QuickLogTemplate] = []
    var exchangeRates: [String: Double] = [:]
    var ratesUpdatedAt: Date = Date()
    var settings: AppSettings = AppSettings()

    // Ephemeral UI state
    var toastMessage: String? = nil
    var toastIsWarning: Bool = false
    var revealedFilmAccountIDs: Set<UUID> = []
    var assistantMessages: [AssistantMessage] = [
        AssistantMessage(
            isUser: false,
            text: "你好，我能帮你翻翻账本。点下面的问题试试，也可以直接问，比如「上个月咖啡花了多少」「这周外卖」。"
        )
    ]
    var isRefreshingRates: Bool = false
    var isAssistantLoading: Bool = false

    private let storageURL: URL
    private let calendar = Calendar.current

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = appSupport.appendingPathComponent("JizhangLedger", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.storageURL = folder.appendingPathComponent("ledger_v1.json")

        loadFromDiskOrSeed()
        if settings.autoRecordRecurring {
            processDueRecurringBillsIfNeeded()
        }
    }

    // MARK: - Persistence

    private func loadFromDiskOrSeed() {
        if let data = try? Data(contentsOf: storageURL),
           let snapshot = try? JSONDecoder().decode(LedgerSnapshot.self, from: data) {
            apply(snapshot: snapshot, persist: false)
        } else {
            let sample = SampleDataSeeder.makeSampleSnapshot()
            apply(snapshot: sample, persist: true)
        }
    }

    func apply(snapshot: LedgerSnapshot, persist: Bool = true) {
        self.accounts = snapshot.accounts.sorted { $0.sortOrder < $1.sortOrder }
        self.categories = snapshot.categories
        self.transactions = snapshot.transactions.sorted { $0.date > $1.date }
        self.recurringBills = snapshot.recurringBills
        self.quickLogs = snapshot.quickLogs
        self.exchangeRates = snapshot.exchangeRates.isEmpty ? SampleDataSeeder.defaultExchangeRates() : snapshot.exchangeRates
        self.ratesUpdatedAt = snapshot.ratesUpdatedAt
        self.settings = snapshot.settings
        if persist { save() }
    }

    func makeSnapshot() -> LedgerSnapshot {
        LedgerSnapshot(
            version: 1,
            exportedAt: Date(),
            accounts: accounts,
            categories: categories,
            transactions: transactions,
            recurringBills: recurringBills,
            quickLogs: quickLogs,
            exchangeRates: exchangeRates,
            ratesUpdatedAt: ratesUpdatedAt,
            settings: settings
        )
    }

    func save() {
        let snap = makeSnapshot()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(snap) {
            try? data.write(to: storageURL, options: .atomic)
        }
    }

    func exportJSONData() -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(makeSnapshot())
    }

    func importJSONData(_ data: Data) -> Bool {
        guard let snap = try? JSONDecoder().decode(LedgerSnapshot.self, from: data) else {
            showToast("导入失败：JSON 格式不正确", isWarning: true)
            return false
        }
        apply(snapshot: snap, persist: true)
        showToast("已成功恢复账本数据")
        return true
    }

    func clearAllDataToEmpty() {
        let empty = SampleDataSeeder.makeEmptySnapshot()
        apply(snapshot: empty, persist: true)
        revealedFilmAccountIDs.removeAll()
        showToast("已清空，先在钱包里添加账户，再记第一笔吧")
    }

    func loadSampleData() {
        let sample = SampleDataSeeder.makeSampleSnapshot()
        apply(snapshot: sample, persist: true)
        revealedFilmAccountIDs.removeAll()
        showToast("已载入演示示例数据")
    }

    // MARK: - Haptics & Toast

    func hapticSelection() {
        guard settings.hapticsEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func hapticImpact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard settings.hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    func hapticSuccess() {
        guard settings.hapticsEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    func showToast(_ message: String, isWarning: Bool = false) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            toastMessage = message
            toastIsWarning = isWarning
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.4))
            if self.toastMessage == message {
                withAnimation(.easeOut(duration: 0.25)) {
                    self.toastMessage = nil
                }
            }
        }
    }

    func togglePrivacyMask() {
        settings.hideAllAmounts.toggle()
        hapticImpact(.soft)
        save()
        if settings.hideAllAmounts {
            showToast("全部金额已隐藏，再点眼睛显示")
        } else {
            showToast("已恢复显示全部金额")
        }
    }

    // MARK: - Currency Conversion & Formatting

    func rateToCNY(for currency: CurrencyCode) -> Double {
        if currency == .cny { return 1.0 }
        return exchangeRates[currency.rawValue] ?? currency.defaultRateToCNY
    }

    func convert(_ amount: Double, from: CurrencyCode, to: CurrencyCode) -> Double {
        if from == to { return amount }
        let inCNY = amount * rateToCNY(for: from)
        let targetRate = rateToCNY(for: to)
        guard targetRate > 0 else { return inCNY }
        return inCNY / targetRate
    }

    func toBase(_ amount: Double, currency: CurrencyCode) -> Double {
        convert(amount, from: currency, to: settings.baseCurrency)
    }

    func formatAmount(_ amount: Double, currency: CurrencyCode? = nil, forceVisible: Bool = false, signed: Bool = false) -> String {
        let cur = currency ?? settings.baseCurrency
        if settings.hideAllAmounts && !forceVisible {
            return "\(cur.symbol)••••"
        }
        let absVal = abs(amount)
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.minimumFractionDigits = cur == .jpy ? 0 : 2
        nf.maximumFractionDigits = cur == .jpy ? 0 : 2
        let numStr = nf.string(from: NSNumber(value: absVal)) ?? String(format: "%.2f", absVal)
        if signed {
            let prefix = amount >= 0 ? "+" : "-"
            return "\(prefix)\(cur.symbol)\(numStr)"
        }
        return amount < 0 ? "-\(cur.symbol)\(numStr)" : "\(cur.symbol)\(numStr)"
    }

    func splitCurrencyParts(_ amount: Double, currency: CurrencyCode? = nil, forceVisible: Bool = false) -> (symbol: String, integer: String, fraction: String) {
        let cur = currency ?? settings.baseCurrency
        if settings.hideAllAmounts && !forceVisible {
            return (cur.symbol, "••••", "")
        }
        let absVal = abs(amount)
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.minimumFractionDigits = 2
        nf.maximumFractionDigits = 2
        let full = nf.string(from: NSNumber(value: absVal)) ?? String(format: "%.2f", absVal)
        let sign = amount < 0 ? "-" : ""
        let parts = full.split(separator: ".")
        if parts.count == 2 {
            return ("\(sign)\(cur.symbol)", String(parts[0]), ".\(parts[1])")
        }
        return ("\(sign)\(cur.symbol)", full, "")
    }

    func compactNumber(_ amount: Double) -> String {
        if settings.hideAllAmounts { return "••" }
        if amount >= 10_000 {
            return String(format: "%.1f万", amount / 10_000)
        } else if amount >= 1_000 {
            return String(format: "%.1fk", amount / 1_000)
        } else {
            return String(format: "%.0f", amount)
        }
    }

    // MARK: - Lookup Helpers

    func category(for id: String) -> CategoryItem {
        categories.first { $0.id == id } ?? CategoryItem(id: id, name: "其他", kind: .expense, sfSymbol: "tag.fill", colorHex: "#8E8E93", sortOrder: 99)
    }

    func account(for id: UUID?) -> Account? {
        guard let id else { return nil }
        return accounts.first { $0.id == id }
    }

    func transactionCount(forCategory id: String) -> Int {
        transactions.filter { $0.categoryID == id }.count
    }

    // MARK: - CRUD Operations

    func addTransaction(_ tx: TransactionRecord) {
        transactions.insert(tx, at: 0)
        transactions.sort { $0.date > $1.date }

        // Adjust account balances
        if let accID = tx.accountID, let idx = accounts.firstIndex(where: { $0.id == accID }) {
            let deltaInAccCur = convert(tx.amount, from: tx.currency, to: accounts[idx].currency)
            switch tx.kind {
            case .expense:
                accounts[idx].balance -= deltaInAccCur
            case .income:
                accounts[idx].balance += deltaInAccCur
            case .transfer:
                accounts[idx].balance -= deltaInAccCur
                if let toID = tx.toAccountID, let toIdx = accounts.firstIndex(where: { $0.id == toID }) {
                    let toDelta = convert(tx.amount, from: tx.currency, to: accounts[toIdx].currency)
                    accounts[toIdx].balance += toDelta
                }
            }
        }
        hapticSuccess()
        save()
    }

    func deleteTransaction(_ id: UUID) {
        guard let idx = transactions.firstIndex(where: { $0.id == id }) else { return }
        let tx = transactions.remove(at: idx)
        if let accID = tx.accountID, let aIdx = accounts.firstIndex(where: { $0.id == accID }) {
            let delta = convert(tx.amount, from: tx.currency, to: accounts[aIdx].currency)
            switch tx.kind {
            case .expense: accounts[aIdx].balance += delta
            case .income: accounts[aIdx].balance -= delta
            case .transfer:
                accounts[aIdx].balance += delta
                if let toID = tx.toAccountID, let toIdx = accounts.firstIndex(where: { $0.id == toID }) {
                    accounts[toIdx].balance -= convert(tx.amount, from: tx.currency, to: accounts[toIdx].currency)
                }
            }
        }
        save()
    }

    func triggerQuickLog(_ template: QuickLogTemplate) -> Bool {
        guard let accID = template.accountID, account(for: accID) != nil else {
            return false // Caller opens QuickLog editor with warning banner
        }
        let tx = TransactionRecord(
            kind: .expense,
            amount: template.amount,
            currency: settings.baseCurrency,
            date: Date(),
            categoryID: template.categoryID,
            accountID: accID,
            title: template.name,
            merchantName: template.merchantName,
            brandID: template.brandID,
            note: "随手记"
        )
        addTransaction(tx)
        showToast("已记一笔「\(template.name)」\(formatAmount(template.amount, forceVisible: true))")
        return true
    }

    func saveQuickLog(_ template: QuickLogTemplate) {
        if let idx = quickLogs.firstIndex(where: { $0.id == template.id }) {
            quickLogs[idx] = template
        } else {
            quickLogs.append(template)
        }
        save()
    }

    func deleteQuickLog(_ id: UUID) {
        quickLogs.removeAll { $0.id == id }
        save()
    }

    func saveAccount(_ account: Account) {
        if let idx = accounts.firstIndex(where: { $0.id == account.id }) {
            accounts[idx] = account
        } else {
            var newAcc = account
            newAcc.sortOrder = accounts.count
            accounts.append(newAcc)
        }
        save()
    }

    func adjustBalance(accountID: UUID, newBalance: Double) {
        guard let idx = accounts.firstIndex(where: { $0.id == accountID }) else { return }
        accounts[idx].balance = newBalance
        hapticSuccess()
        save()
        showToast("已更新「\(accounts[idx].name)」余额")
    }

    func deleteAccount(_ id: UUID) {
        accounts.removeAll { $0.id == id }
        save()
    }

    func saveRecurringBill(_ bill: RecurringBill) {
        if let idx = recurringBills.firstIndex(where: { $0.id == bill.id }) {
            recurringBills[idx] = bill
        } else {
            recurringBills.append(bill)
        }
        save()
        NotificationService.rescheduleAll(bills: recurringBills, settings: settings)
    }

    func markRecurringBillPaid(_ billID: UUID) {
        guard let idx = recurringBills.firstIndex(where: { $0.id == billID }) else { return }
        var bill = recurringBills[idx]
        let log = BillPaymentLog(date: Date(), amount: bill.amount, currency: bill.currency, statusLabel: "已扣")
        bill.paidHistory.append(log)
        bill.nextDueDate = bill.cycle.nextDate(after: bill.nextDueDate, calendar: calendar)
        recurringBills[idx] = bill

        let tx = TransactionRecord(
            kind: .expense,
            amount: bill.amount,
            currency: bill.currency,
            date: Date(),
            categoryID: bill.categoryID,
            accountID: bill.accountID,
            title: bill.name,
            merchantName: bill.name,
            brandID: bill.brandID,
            note: "周期账单已扣",
            recurringBillID: bill.id,
            isAutoCharged: true
        )
        addTransaction(tx)
        showToast("已标记「\(bill.name)」扣款成功")
        NotificationService.rescheduleAll(bills: recurringBills, settings: settings)
    }

    func togglePauseRecurringBill(_ billID: UUID) {
        guard let idx = recurringBills.firstIndex(where: { $0.id == billID }) else { return }
        recurringBills[idx].status = recurringBills[idx].status == .paused ? .active : .paused
        hapticImpact(.medium)
        save()
        NotificationService.rescheduleAll(bills: recurringBills, settings: settings)
    }

    func cancelRecurringBill(_ billID: UUID) {
        guard let idx = recurringBills.firstIndex(where: { $0.id == billID }) else { return }
        recurringBills[idx].status = .cancelled
        hapticImpact(.heavy)
        save()
        NotificationService.rescheduleAll(bills: recurringBills, settings: settings)
    }

    func deleteRecurringBill(_ billID: UUID) {
        recurringBills.removeAll { $0.id == billID }
        save()
        NotificationService.rescheduleAll(bills: recurringBills, settings: settings)
    }

    func processDueRecurringBillsIfNeeded() {
        let now = Date()
        var changed = false
        for i in recurringBills.indices {
            if recurringBills[i].status == .active && recurringBills[i].autoRecord && recurringBills[i].nextDueDate < calendar.startOfDay(for: now) {
                var safety = 0
                while recurringBills[i].nextDueDate < calendar.startOfDay(for: now) && safety < 6 {
                    let due = recurringBills[i].nextDueDate
                    let bill = recurringBills[i]
                    recurringBills[i].paidHistory.append(BillPaymentLog(date: due, amount: bill.amount, currency: bill.currency))
                    recurringBills[i].nextDueDate = bill.cycle.nextDate(after: due, calendar: calendar)
                    let tx = TransactionRecord(
                        kind: .expense,
                        amount: bill.amount,
                        currency: bill.currency,
                        date: due,
                        categoryID: bill.categoryID,
                        accountID: bill.accountID,
                        title: bill.name,
                        merchantName: bill.name,
                        brandID: bill.brandID,
                        note: "自动记账",
                        recurringBillID: bill.id,
                        isAutoCharged: true
                    )
                    transactions.insert(tx, at: 0)
                    changed = true
                    safety += 1
                }
            }
        }
        if changed {
            transactions.sort { $0.date > $1.date }
            save()
        }
    }

    // MARK: - Overview & Analytics Computations

    var activeRecurringBills: [RecurringBill] {
        recurringBills
            .filter { $0.status == .active }
            .sorted { $0.nextDueDate < $1.nextDueDate }
    }

    var monthlyFixedRecurringTotal: Double {
        activeRecurringBills.reduce(0) { sum, bill in
            sum + toBase(bill.amount * bill.cycle.monthlyMultiplier, currency: bill.currency)
        }
    }

    func transactions(inMonthOf date: Date) -> [TransactionRecord] {
        transactions.filter { calendar.isDate($0.date, equalTo: date, toGranularity: .month) }
    }

    func transactions(inYearOf date: Date) -> [TransactionRecord] {
        transactions.filter { calendar.isDate($0.date, equalTo: date, toGranularity: .year) }
    }

    func monthlyExpense(for monthDate: Date = Date()) -> Double {
        transactions(inMonthOf: monthDate)
            .filter { $0.kind == .expense }
            .reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
    }

    func monthlyIncome(for monthDate: Date = Date()) -> Double {
        transactions(inMonthOf: monthDate)
            .filter { $0.kind == .income }
            .reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
    }

    func monthlyTransactionCount(for monthDate: Date = Date()) -> Int {
        transactions(inMonthOf: monthDate).count
    }

    func remainingRecurringTotal(inMonthOf monthDate: Date = Date()) -> (amount: Double, count: Int) {
        let startToday = calendar.startOfDay(for: Date())
        let matching = activeRecurringBills.filter { bill in
            calendar.isDate(bill.nextDueDate, equalTo: monthDate, toGranularity: .month) &&
            calendar.startOfDay(for: bill.nextDueDate) >= startToday
        }
        let sum = matching.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
        return (sum, matching.count)
    }

    func budgetMetrics(for monthDate: Date = Date()) -> (spent: Double, remaining: Double, ratio: Double, dailyAllowance: Double) {
        let spent = monthlyExpense(for: monthDate)
        let budget = max(settings.monthlyBudget, 1)
        let remaining = max(budget - spent, 0)
        let ratio = min(spent / budget, 1.0)
        let range = calendar.range(of: .day, in: .month, for: monthDate)
        let totalDays = range?.count ?? 30
        let currentDay = calendar.component(.day, from: Date())
        let daysLeft = max(totalDays - currentDay + 1, 1)
        return (spent, remaining, ratio, remaining / Double(daysLeft))
    }

    func netWorth(in currency: CurrencyCode) -> Double {
        accounts
            .filter { $0.countsTowardNetWorth }
            .reduce(0) { sum, acc in
                sum + convert(acc.balance, from: acc.currency, to: currency)
            }
    }

    // MARK: - Overview 3D Ticket Deck & Ruler

    func ticketDeckItems() -> [TicketDeckItem] {
        let today = calendar.startOfDay(for: Date())
        var result: [TicketDeckItem] = []

        // 1. Past 5 days with transactions (if any) + Today
        let todayTxs = transactions.filter { calendar.isDate($0.date, inSameDayAs: today) && $0.kind == .expense }
        if todayTxs.isEmpty {
            result.append(TicketDeckItem(
                id: "today_empty",
                date: today,
                dayOffsetFromToday: 0,
                title: "今天还没记账",
                subtitle: formattedShortDateWeekday(today),
                baseAmount: 0,
                originalAmount: nil,
                originalCurrency: nil,
                countText: "点一下，记一笔",
                brandID: nil,
                categorySF: "plus",
                accentHex: "#965239",
                isUpcomingBill: false,
                recurringBillID: nil,
                isEmptyTodayPlaceholder: true
            ))
        } else {
            let sum = todayTxs.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            let lead = todayTxs.first!
            let cat = category(for: lead.categoryID)
            let title = todayTxs.count > 1 ? "\(lead.title) 等 \(todayTxs.count) 笔" : lead.title
            result.append(TicketDeckItem(
                id: "today_tx",
                date: today,
                dayOffsetFromToday: 0,
                title: title,
                subtitle: formattedShortDateWeekday(today),
                baseAmount: sum,
                originalAmount: nil,
                originalCurrency: nil,
                countText: "\(todayTxs.count) 笔",
                brandID: lead.brandID,
                categorySF: cat.sfSymbol,
                accentHex: "#B8734B",
                isUpcomingBill: false,
                recurringBillID: nil,
                isEmptyTodayPlaceholder: false
            ))
        }

        // 2. Upcoming active recurring bills grouped by day
        let upcoming = activeRecurringBills.filter { calendar.startOfDay(for: $0.nextDueDate) >= today }
        let grouped = Dictionary(grouping: upcoming) { calendar.startOfDay(for: $0.nextDueDate) }
        let sortedDays = grouped.keys.sorted()

        for day in sortedDays {
            guard let dayBills = grouped[day], let first = dayBills.first else { continue }
            let offset = calendar.dateComponents([.day], from: today, to: day).day ?? 0
            let totalBase = dayBills.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            let sameCurrency = dayBills.allSatisfy { $0.currency == first.currency }
            let totalOrig = sameCurrency ? dayBills.reduce(0) { $0 + $1.amount } : nil
            let title = dayBills.count > 1 ? "\(first.name) 等 \(dayBills.count) 笔" : first.name
            let subtitle = "\(formattedShortDateWeekday(day)) · 待扣"

            result.append(TicketDeckItem(
                id: "bill_\(first.id.uuidString)",
                date: day,
                dayOffsetFromToday: offset,
                title: title,
                subtitle: subtitle,
                baseAmount: totalBase,
                originalAmount: first.currency == settings.baseCurrency ? nil : totalOrig,
                originalCurrency: first.currency == settings.baseCurrency ? nil : first.currency,
                countText: nil,
                brandID: first.brandID,
                categorySF: nil,
                accentHex: first.accentHex,
                isUpcomingBill: true,
                recurringBillID: first.id,
                isEmptyTodayPlaceholder: false
            ))
        }

        return result
    }

    func formattedShortDateWeekday(_ date: Date) -> String {
        let m = calendar.component(.month, from: date)
        let d = calendar.component(.day, from: date)
        let wd = weekdayChinese(date)
        return "\(m)月\(d)日 \(wd)"
    }

    func weekdayChinese(_ date: Date) -> String {
        let w = calendar.component(.weekday, from: date)
        let map = [1: "周日", 2: "周一", 3: "周二", 4: "周三", 5: "周四", 6: "周五", 7: "周六"]
        return map[w] ?? ""
    }

    func relativeDayHeadline(offset: Int) -> String {
        if offset == 0 { return "今天" }
        if offset == 1 { return "明天" }
        if offset == -1 { return "昨天" }
        if offset > 0 { return "\(offset) 天后" }
        return "\(-offset) 天前"
    }

    // MARK: - Weekly Chart & Shortfall

    func weeklyBarPoints() -> (points: [WeeklyBarPoint], totalSpent: Double) {
        let today = calendar.startOfDay(for: Date())
        // Find Monday of current week
        let weekday = calendar.component(.weekday, from: today) // 1=Sun, 2=Mon...
        let daysFromMonday = (weekday + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -daysFromMonday, to: today) else {
            return ([], 0)
        }
        let labels = ["一", "二", "三", "四", "五", "六", "日"]
        var points: [WeeklyBarPoint] = []
        var total = 0.0

        for i in 0..<7 {
            let day = calendar.date(byAdding: .day, value: i, to: monday) ?? monday
            let spent = transactions
                .filter { $0.kind == .expense && calendar.isDate($0.date, inSameDayAs: day) }
                .reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            let projected = activeRecurringBills
                .filter { calendar.isDate($0.nextDueDate, inSameDayAs: day) && day >= today }
                .reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            total += spent
            points.append(WeeklyBarPoint(id: i, label: labels[i], spent: spent, projected: projected, isToday: calendar.isDate(day, inSameDayAs: today)))
        }
        return (points, total)
    }

    // MARK: - Account Forecast & Shortfall Engine

    func forecast(for account: Account, horizonDays: Int = 55) -> AccountShortfallInfo {
        let today = calendar.startOfDay(for: Date())
        let endDate = calendar.date(byAdding: .day, value: horizonDays, to: today) ?? today
        let linkedBills = activeRecurringBills.filter { $0.accountID == account.id }

        // Expand all upcoming occurrences within horizon
        struct ScheduledCharge {
            let date: Date
            let amountInAccCur: Double
            let name: String
        }

        var charges: [ScheduledCharge] = []
        for bill in linkedBills {
            var curDate = calendar.startOfDay(for: bill.nextDueDate)
            var guardCount = 0
            while curDate <= endDate && guardCount < 10 {
                if curDate >= today {
                    let amt = convert(bill.amount, from: bill.currency, to: account.currency)
                    charges.append(ScheduledCharge(date: curDate, amountInAccCur: amt, name: bill.name))
                }
                curDate = calendar.startOfDay(for: bill.cycle.nextDate(after: curDate, calendar: calendar))
                guardCount += 1
            }
        }
        charges.sort { $0.date < $1.date }

        var running = account.balance
        var points: [ForecastStepPoint] = [ForecastStepPoint(id: 0, date: today, balance: running, eventLabel: "当前余额")]
        var firstShortDate: Date? = nil
        var firstShortName: String? = nil

        var idx = 1
        for ch in charges {
            running -= ch.amountInAccCur
            points.append(ForecastStepPoint(id: idx, date: ch.date, balance: running, eventLabel: ch.name))
            idx += 1
            if account.kind != .credit && running < 0 && firstShortDate == nil {
                firstShortDate = ch.date
                firstShortName = ch.name
            }
        }
        points.append(ForecastStepPoint(id: idx, date: endDate, balance: running, eventLabel: nil))

        let shortfallAcc = (account.kind != .credit && running < 0) ? abs(running) : 0
        let shortfallBase = toBase(shortfallAcc, currency: account.currency)

        return AccountShortfallInfo(
            account: account,
            currentBalance: account.balance,
            endOfNextMonthBalance: running,
            firstShortfallDate: firstShortDate,
            firstShortfallBillName: firstShortName,
            shortfallAmountInAccountCurrency: shortfallAcc,
            shortfallAmountInBaseCurrency: shortfallBase,
            nextBillDate: charges.first?.date,
            nextBillName: charges.first?.name,
            forecastPoints: points
        )
    }

    func allAccountShortfalls() -> (shortAccounts: [AccountShortfallInfo], totalGapBase: Double) {
        let infos = accounts.map { forecast(for: $0) }
        let short = infos.filter { $0.isShort }
        let gap = short.reduce(0) { $0 + $1.shortfallAmountInBaseCurrency }
        return (short, gap)
    }

    // MARK: - Report Computations

    func sixMonthSeries(endingAt monthDate: Date) -> [SixMonthPoint] {
        var list: [SixMonthPoint] = []
        for i in (0..<6).reversed() {
            guard let mDate = calendar.date(byAdding: .month, value: -i, to: monthDate) else { continue }
            let mNum = calendar.component(.month, from: mDate)
            let isCurrent = calendar.isDate(mDate, equalTo: Date(), toGranularity: .month)
            let spent = monthlyExpense(for: mDate)
            let income = monthlyIncome(for: mDate)
            let projected = isCurrent ? remainingRecurringTotal(inMonthOf: mDate).amount : 0
            list.append(SixMonthPoint(
                id: "\(calendar.component(.year, from: mDate))-\(mNum)",
                monthDate: mDate,
                label: "\(mNum)月",
                spent: spent,
                projected: projected,
                income: income,
                isCurrentMonth: isCurrent
            ))
        }
        return list
    }

    func categoryBreakdown(for date: Date, isYearly: Bool) -> [CategoryBreakdownPoint] {
        let source = isYearly ? transactions(inYearOf: date) : transactions(inMonthOf: date)
        let expenses = source.filter { $0.kind == .expense }
        let total = expenses.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
        guard total > 0 else { return [] }

        let grouped = Dictionary(grouping: expenses) { $0.categoryID }
        return grouped.map { catID, items in
            let sum = items.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            return CategoryBreakdownPoint(
                id: catID,
                category: category(for: catID),
                amount: sum,
                percentage: sum / total,
                count: items.count
            )
        }
        .sorted { $0.amount > $1.amount }
    }

    func merchantRankings(for date: Date, isYearly: Bool) -> [MerchantRankingItem] {
        let source = isYearly ? transactions(inYearOf: date) : transactions(inMonthOf: date)
        let expenses = source.filter { $0.kind == .expense }
        let grouped = Dictionary(grouping: expenses) { tx in
            (tx.merchantName?.isEmpty == false ? tx.merchantName! : tx.title)
        }
        var raw: [(name: String, brandID: String?, hex: String, amount: Double, count: Int)] = grouped.map { name, items in
            let sum = items.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            let bid = items.compactMap(\.brandID).first
            let hex = bid != nil ? BrandCatalog.accentHex(for: bid) : category(for: items.first?.categoryID ?? "").colorHex
            return (name, bid, hex, sum, items.count)
        }
        raw.sort { $0.amount > $1.amount }
        let maxAmt = max(raw.first?.amount ?? 1, 1)
        return raw.prefix(8).map {
            MerchantRankingItem(
                id: $0.name,
                name: $0.name,
                brandID: $0.brandID,
                accentHex: $0.hex,
                amount: $0.amount,
                count: $0.count,
                shareOfTop: $0.amount / maxAmt
            )
        }
    }

    // MARK: - Network Actions

    @MainActor
    func refreshExchangeRates() async {
        guard settings.networkEnabled else {
            showToast("当前已关闭联网，无法更新汇率", isWarning: true)
            return
        }
        isRefreshingRates = true
        defer { isRefreshingRates = false }
        let updated = await ExchangeRateService.fetchLatestRatesToCNY(fallback: exchangeRates)
        exchangeRates = updated
        ratesUpdatedAt = Date()
        save()
        showToast("汇率已更新至最新市场价")
    }

    @MainActor
    func askAssistant(_ prompt: String) async {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        assistantMessages.append(AssistantMessage(isUser: true, text: trimmed))
        hapticImpact(.light)

        if settings.useGeminiAssistant && settings.networkEnabled && !settings.geminiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            isAssistantLoading = true
            let summary = LocalAssistantEngine.ledgerSummaryContext(store: self)
            let reply = await GeminiAssistantClient.ask(
                apiKey: settings.geminiAPIKey,
                model: settings.geminiModelID,
                ledgerContext: summary,
                question: trimmed
            )
            isAssistantLoading = false
            assistantMessages.append(AssistantMessage(isUser: false, text: reply))
        } else {
            let reply = LocalAssistantEngine.answer(question: trimmed, store: self)
            assistantMessages.append(AssistantMessage(isUser: false, text: reply))
        }
    }
}
