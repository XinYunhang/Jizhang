import Foundation
import SwiftUI
import Observation
import UIKit
import WidgetKit

// MARK: - Stacked Icon Token for Ticket & Calendar Cells

struct StackedIconBadge: Hashable {
    let brandID: String?
    let sfSymbol: String?
    let hex: String
}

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
    let primaryIcon: StackedIconBadge
    let backIcons: [StackedIconBadge]
    let accentHex: String
    let isUpcomingBill: Bool
    let recurringBillID: UUID?
    let isEmptyTodayPlaceholder: Bool
}

struct WeeklyBarPoint: Identifiable {
    let id: Int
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
            text: "你好，我是 DeepSeek V4.1 Flash 记账助手。可以直接问我账本、一句话连记多笔（如「早饭煎饼 12 微信，瑞幸 12.9 支付宝」），或点左下角按钮原生看图一键记账。"
        )
    ]
    var isRefreshingRates: Bool = false
    var isAssistantLoading: Bool = false
    var isSyncingMCP: Bool = false
    var pendingShortcutScanRequested: Bool = false
    var pendingQuickAddRequested: Bool = false

    private let calendar = Calendar.current

    static var sharedStorageURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = appSupport.appendingPathComponent("JizhangLedger", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // v2 clean empty-slate storage so user always tests from zero prefilled data
        return folder.appendingPathComponent("ledger_v2.json")
    }

    static func loadSnapshotFromDisk() -> LedgerSnapshot {
        if let data = try? Data(contentsOf: sharedStorageURL),
           let snap = try? JSONDecoder().decode(LedgerSnapshot.self, from: data) {
            return snap
        }
        return SampleDataSeeder.makeEmptySnapshot()
    }

    static func saveSnapshotToDisk(_ snapshot: LedgerSnapshot) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(snapshot) {
            try? data.write(to: sharedStorageURL, options: .atomic)
        }
    }

    init() {
        loadFromDiskEmptyFirst()
        if settings.autoRecordRecurring {
            processDueRecurringBillsIfNeeded()
        }
        NotificationCenter.default.addObserver(
            forName: .jizhangLedgerDidUpdateExternally,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reloadFromDisk()
        }
    }

    // MARK: - Persistence (Empty-First: ZERO prefilled sample data!)

    private func loadFromDiskEmptyFirst() {
        let url = Self.sharedStorageURL
        if let data = try? Data(contentsOf: url),
           let snapshot = try? JSONDecoder().decode(LedgerSnapshot.self, from: data) {
            apply(snapshot: snapshot, persist: false)
        } else {
            // Strictly start completely empty for authentic real-user testing
            let empty = SampleDataSeeder.makeEmptySnapshot()
            apply(snapshot: empty, persist: true)
        }
    }

    func reloadFromDisk() {
        let snap = Self.loadSnapshotFromDisk()
        apply(snapshot: snap, persist: false)
    }

    func apply(snapshot: LedgerSnapshot, persist: Bool = true) {
        self.accounts = snapshot.accounts.sorted { $0.sortOrder < $1.sortOrder }
        self.categories = snapshot.categories.isEmpty ? SampleDataSeeder.defaultCategories : snapshot.categories
        self.transactions = snapshot.transactions.sorted { $0.date > $1.date }
        self.recurringBills = snapshot.recurringBills
        self.quickLogs = snapshot.quickLogs
        self.exchangeRates = snapshot.exchangeRates.isEmpty ? SampleDataSeeder.defaultExchangeRates() : snapshot.exchangeRates
        self.ratesUpdatedAt = snapshot.ratesUpdatedAt
        var loadedSettings = snapshot.settings
        if loadedSettings.aiProvider == .deepseek && loadedSettings.aiModelID == "deepseek-chat" {
            loadedSettings.aiModelID = "deepseek-flash"
        }
        self.settings = loadedSettings
        if persist { save() }
        else { syncWidgetSnapshot() }
    }

    func makeSnapshot() -> LedgerSnapshot {
        LedgerSnapshot(
            version: 2,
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
        Self.saveSnapshotToDisk(snap)
        syncWidgetSnapshot()
        if settings.mcpAutoSync && settings.networkEnabled && !settings.mcpServerURL.isEmpty {
            Task { await syncWithMCPServer(silent: true) }
        }
    }

    func syncWidgetSnapshot() {
        let now = Date()
        let mNum = calendar.component(.month, from: now)
        let mExp = monthlyExpense(for: now)
        let mInc = monthlyIncome(for: now)
        let remBills = remainingRecurringTotal(inMonthOf: now)
        let range = calendar.range(of: .day, in: .month, for: now)
        let totalDays = range?.count ?? 30
        let daysLeft = max(totalDays - calendar.component(.day, from: now) + 1, 1)
        let safeRemaining = max(settings.monthlyBudget - mExp - remBills.amount, 0)
        let todayExp = transactions
            .filter { $0.kind == .expense && calendar.isDateInToday($0.date) }
            .reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }

        let nextBill = activeRecurringBills.first
        let nextDays = nextBill.map {
            max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: $0.nextDueDate)).day ?? 0)
        }

        let widgetSnap = WidgetSharedSnapshot(
            updatedAt: now,
            currencySymbol: settings.baseCurrency.symbol,
            monthNumber: mNum,
            monthlyExpense: mExp,
            monthlyIncome: mInc,
            monthlyNetIncome: mInc - mExp,
            monthlyBudget: settings.monthlyBudget,
            safeDailyAllowance: safeRemaining / Double(daysLeft),
            todayExpense: todayExp,
            nextBillName: nextBill?.name,
            nextBillAmount: nextBill.map { toBase($0.amount, currency: $0.currency) },
            nextBillDaysLeft: nextDays,
            hideAmounts: settings.hideAllAmounts
        )
        WidgetSharedSnapshot.save(widgetSnap)
        WidgetCenter.shared.reloadAllTimelines()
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
        let currentSettings = settings
        var empty = SampleDataSeeder.makeEmptySnapshot()
        empty.settings = currentSettings
        apply(snapshot: empty, persist: true)
        revealedFilmAccountIDs.removeAll()
        showToast("已清空全部数据，可从零开始记录")
    }

    // MARK: - Haptics & Toast

    func hapticSelection() {
        guard settings.hapticsEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func hapticGearTick(intensity: CGFloat = 0.5) {
        guard settings.hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: intensity)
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
        showToast(settings.hideAllAmounts ? "全部金额已隐藏，再点眼睛显示" : "已恢复显示全部金额")
    }

    // MARK: - Currency Conversion & Formatting

    func rateToCNY(for currency: CurrencyCode) -> Double {
        currency == .cny ? 1.0 : (exchangeRates[currency.rawValue] ?? currency.defaultRateToCNY)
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

    /// Formats net income without leading '+' for positive values, with '-' for negative values (Notion #7)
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
        // Normalize date precision cleanly while preserving chronological order within day
        transactions.insert(tx, at: 0)
        transactions.sort { $0.date > $1.date }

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

    func updateTransaction(_ updated: TransactionRecord) {
        guard let idx = transactions.firstIndex(where: { $0.id == updated.id }) else { return }
        let old = transactions[idx]

        // 1. Reverse old balance effect
        if let oldAccID = old.accountID, let aIdx = accounts.firstIndex(where: { $0.id == oldAccID }) {
            let oldDelta = convert(old.amount, from: old.currency, to: accounts[aIdx].currency)
            switch old.kind {
            case .expense: accounts[aIdx].balance += oldDelta
            case .income: accounts[aIdx].balance -= oldDelta
            case .transfer:
                accounts[aIdx].balance += oldDelta
                if let oldToID = old.toAccountID, let toIdx = accounts.firstIndex(where: { $0.id == oldToID }) {
                    accounts[toIdx].balance -= convert(old.amount, from: old.currency, to: accounts[toIdx].currency)
                }
            }
        }

        // 2. Replace & re-apply new balance effect
        transactions[idx] = updated
        transactions.sort { $0.date > $1.date }

        if let newAccID = updated.accountID, let aIdx = accounts.firstIndex(where: { $0.id == newAccID }) {
            let newDelta = convert(updated.amount, from: updated.currency, to: accounts[aIdx].currency)
            switch updated.kind {
            case .expense: accounts[aIdx].balance -= newDelta
            case .income: accounts[aIdx].balance += newDelta
            case .transfer:
                accounts[aIdx].balance -= newDelta
                if let newToID = updated.toAccountID, let toIdx = accounts.firstIndex(where: { $0.id == newToID }) {
                    accounts[toIdx].balance += convert(updated.amount, from: updated.currency, to: accounts[toIdx].currency)
                }
            }
        }

        hapticSuccess()
        save()
        showToast("已更新账单「\(updated.title)」")
    }

    func importTransactionsBatch(_ items: [TransactionRecord], adjustBalances: Bool = false) {
        guard !items.isEmpty else { return }
        for tx in items {
            transactions.insert(tx, at: 0)
            if adjustBalances, let accID = tx.accountID, let idx = accounts.firstIndex(where: { $0.id == accID }) {
                let delta = convert(tx.amount, from: tx.currency, to: accounts[idx].currency)
                if tx.kind == .expense { accounts[idx].balance -= delta }
                else if tx.kind == .income { accounts[idx].balance += delta }
            }
        }
        transactions.sort { $0.date > $1.date }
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

    // MARK: - Overview 3D Poker-Fan Ticket Deck (Notion #2 Priority Logic!)
    // Includes:
    // 1. Past days (within last 45 days) that have expenses (earliest expense on top + tilted back icons)
    // 2. Today (prioritizing active recurring bills due today first, else earliest expense today, else empty card)
    // 3. Upcoming future days with active recurring bills (or future logged transactions)

    func ticketDeckItems() -> [TicketDeckItem] {
        let today = calendar.startOfDay(for: Date())
        let cutoffPast = calendar.date(byAdding: .day, value: -45, to: today) ?? today
        var result: [TicketDeckItem] = []

        // 1. Past days with expenses (sorted oldest -> newest leading up to Today)
        let pastExpenses = transactions.filter {
            $0.kind == .expense &&
            calendar.startOfDay(for: $0.date) < today &&
            calendar.startOfDay(for: $0.date) >= cutoffPast
        }
        let pastGrouped = Dictionary(grouping: pastExpenses) { calendar.startOfDay(for: $0.date) }
        for day in pastGrouped.keys.sorted() {
            guard let dayList = pastGrouped[day]?.sorted(by: { $0.date < $1.date }),
                  let earliest = dayList.first else { continue }
            let offset = calendar.dateComponents([.day], from: today, to: day).day ?? 0
            let sum = dayList.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            let leadCat = category(for: earliest.categoryID)
            let leadHex = earliest.brandID != nil ? BrandCatalog.accentHex(for: earliest.brandID) : leadCat.colorHex
            let primary = StackedIconBadge(brandID: earliest.brandID, sfSymbol: leadCat.sfSymbol, hex: leadHex)
            let back: [StackedIconBadge] = dayList.dropFirst().prefix(2).map { tx in
                let c = category(for: tx.categoryID)
                return StackedIconBadge(brandID: tx.brandID, sfSymbol: c.sfSymbol, hex: tx.brandID != nil ? BrandCatalog.accentHex(for: tx.brandID) : c.colorHex)
            }
            let title = dayList.count > 1 ? "\(earliest.title) 等 \(dayList.count) 笔" : earliest.title
            let subtitle = dayList.count == 1 ? "\(formattedShortDateWeekday(day)) · \(formattedTimeOnly(earliest.date))" : formattedShortDateWeekday(day)
            result.append(TicketDeckItem(
                id: "past_\(Int(day.timeIntervalSince1970))",
                date: day,
                dayOffsetFromToday: offset,
                title: title,
                subtitle: subtitle,
                baseAmount: sum,
                originalAmount: nil,
                originalCurrency: nil,
                countText: "\(dayList.count) 笔",
                primaryIcon: primary,
                backIcons: back,
                accentHex: leadHex,
                isUpcomingBill: false,
                recurringBillID: nil,
                isEmptyTodayPlaceholder: false
            ))
        }

        // 2. Today card (priority: recurring bills due today -> earliest expense today -> empty placeholder)
        let todayBills = activeRecurringBills.filter { calendar.isDate($0.nextDueDate, inSameDayAs: today) }
        let todayExpensesAsc = transactions
            .filter { calendar.isDate($0.date, inSameDayAs: today) && $0.kind == .expense }
            .sorted { $0.date < $1.date }

        if !todayBills.isEmpty {
            let lead = todayBills[0]
            let totalCount = todayBills.count + todayExpensesAsc.count
            let totalBase = todayBills.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
                + todayExpensesAsc.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            let primary = StackedIconBadge(brandID: lead.brandID, sfSymbol: "repeat", hex: lead.accentHex)
            var back: [StackedIconBadge] = []
            for b in todayBills.dropFirst().prefix(2) {
                back.append(StackedIconBadge(brandID: b.brandID, sfSymbol: "repeat", hex: b.accentHex))
            }
            for tx in todayExpensesAsc.prefix(max(0, 2 - back.count)) {
                let c = category(for: tx.categoryID)
                back.append(StackedIconBadge(brandID: tx.brandID, sfSymbol: c.sfSymbol, hex: tx.brandID != nil ? BrandCatalog.accentHex(for: tx.brandID) : c.colorHex))
            }
            let title = totalCount > 1 ? "\(lead.name) 等 \(totalCount) 笔" : lead.name
            result.append(TicketDeckItem(
                id: "today_bill_\(lead.id.uuidString)",
                date: today,
                dayOffsetFromToday: 0,
                title: title,
                subtitle: "\(formattedShortDateWeekday(today)) · 今日待扣",
                baseAmount: totalBase,
                originalAmount: (totalCount == 1 && lead.currency != settings.baseCurrency) ? lead.amount : nil,
                originalCurrency: (totalCount == 1 && lead.currency != settings.baseCurrency) ? lead.currency : nil,
                countText: totalCount > 1 ? "\(totalCount) 笔" : nil,
                primaryIcon: primary,
                backIcons: back,
                accentHex: lead.accentHex,
                isUpcomingBill: true,
                recurringBillID: lead.id,
                isEmptyTodayPlaceholder: false
            ))
        } else if let earliest = todayExpensesAsc.first {
            let sum = todayExpensesAsc.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            let leadCat = category(for: earliest.categoryID)
            let leadHex = earliest.brandID != nil ? BrandCatalog.accentHex(for: earliest.brandID) : leadCat.colorHex
            let primary = StackedIconBadge(brandID: earliest.brandID, sfSymbol: leadCat.sfSymbol, hex: leadHex)
            let back: [StackedIconBadge] = todayExpensesAsc.dropFirst().prefix(2).map { tx in
                let c = category(for: tx.categoryID)
                return StackedIconBadge(brandID: tx.brandID, sfSymbol: c.sfSymbol, hex: tx.brandID != nil ? BrandCatalog.accentHex(for: tx.brandID) : c.colorHex)
            }
            let title = todayExpensesAsc.count > 1 ? "\(earliest.title) 等 \(todayExpensesAsc.count) 笔" : earliest.title
            let subtitle = todayExpensesAsc.count == 1 ? "今天 · \(formattedTimeOnly(earliest.date))" : formattedShortDateWeekday(today)
            result.append(TicketDeckItem(
                id: "today_tx",
                date: today,
                dayOffsetFromToday: 0,
                title: title,
                subtitle: subtitle,
                baseAmount: sum,
                originalAmount: nil,
                originalCurrency: nil,
                countText: "\(todayExpensesAsc.count) 笔",
                primaryIcon: primary,
                backIcons: back,
                accentHex: leadHex,
                isUpcomingBill: false,
                recurringBillID: nil,
                isEmptyTodayPlaceholder: false
            ))
        } else {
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
                primaryIcon: StackedIconBadge(brandID: nil, sfSymbol: "plus", hex: "#965239"),
                backIcons: [],
                accentHex: "#965239",
                isUpcomingBill: false,
                recurringBillID: nil,
                isEmptyTodayPlaceholder: true
            ))
        }

        // 3. Future days with active recurring bills (strictly after today)
        let futureBills = activeRecurringBills.filter { calendar.startOfDay(for: $0.nextDueDate) > today }
        let grouped = Dictionary(grouping: futureBills) { calendar.startOfDay(for: $0.nextDueDate) }
        for day in grouped.keys.sorted() {
            guard let dayBills = grouped[day], let first = dayBills.first else { continue }
            let offset = calendar.dateComponents([.day], from: today, to: day).day ?? 0
            let totalBase = dayBills.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            let sameCurrency = dayBills.allSatisfy { $0.currency == first.currency }
            let totalOrig = sameCurrency ? dayBills.reduce(0) { $0 + $1.amount } : nil
            let title = dayBills.count > 1 ? "\(first.name) 等 \(dayBills.count) 笔" : first.name
            let primary = StackedIconBadge(brandID: first.brandID, sfSymbol: "repeat", hex: first.accentHex)
            let back = dayBills.dropFirst().prefix(2).map { StackedIconBadge(brandID: $0.brandID, sfSymbol: "repeat", hex: $0.accentHex) }

            result.append(TicketDeckItem(
                id: "bill_\(first.id.uuidString)",
                date: day,
                dayOffsetFromToday: offset,
                title: title,
                subtitle: "\(formattedShortDateWeekday(day)) · 待扣",
                baseAmount: totalBase,
                originalAmount: first.currency == settings.baseCurrency ? nil : totalOrig,
                originalCurrency: first.currency == settings.baseCurrency ? nil : first.currency,
                countText: dayBills.count > 1 ? "\(dayBills.count) 笔待扣" : nil,
                primaryIcon: primary,
                backIcons: Array(back),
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
        return "\(m)月\(d)日 \(weekdayChinese(date))"
    }

    func formattedMonthDay(_ date: Date) -> String {
        if calendar.isDateInToday(date) { return "今天" }
        if calendar.isDateInYesterday(date) { return "昨天" }
        let m = calendar.component(.month, from: date)
        let d = calendar.component(.day, from: date)
        return "\(m)月\(d)日"
    }

    func formattedTimeOnly(_ date: Date) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "HH:mm"
        return df.string(from: date)
    }

    func formattedDateTime(_ date: Date) -> String {
        "\(formattedMonthDay(date)) \(formattedTimeOnly(date))"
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
        return offset > 0 ? "\(offset) 天后" : "\(-offset) 天前"
    }

    // MARK: - Weekly Chart & Account Forecast

    func weeklyBarPoints() -> (points: [WeeklyBarPoint], totalSpent: Double) {
        let today = calendar.startOfDay(for: Date())
        let weekday = calendar.component(.weekday, from: today)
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

    func forecast(for account: Account, horizonDays: Int = 55) -> AccountShortfallInfo {
        let today = calendar.startOfDay(for: Date())
        let endDate = calendar.date(byAdding: .day, value: horizonDays, to: today) ?? today
        let linkedBills = activeRecurringBills.filter { $0.accountID == account.id }

        struct ScheduledCharge { let date: Date; let amountInAccCur: Double; let name: String }
        var charges: [ScheduledCharge] = []
        for bill in linkedBills {
            var curDate = calendar.startOfDay(for: bill.nextDueDate)
            var guardCount = 0
            while curDate <= endDate && guardCount < 10 {
                if curDate >= today {
                    charges.append(ScheduledCharge(
                        date: curDate,
                        amountInAccCur: convert(bill.amount, from: bill.currency, to: account.currency),
                        name: bill.name
                    ))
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
        return AccountShortfallInfo(
            account: account,
            currentBalance: account.balance,
            endOfNextMonthBalance: running,
            firstShortfallDate: firstShortDate,
            firstShortfallBillName: firstShortName,
            shortfallAmountInAccountCurrency: shortfallAcc,
            shortfallAmountInBaseCurrency: toBase(shortfallAcc, currency: account.currency),
            nextBillDate: charges.first?.date,
            nextBillName: charges.first?.name,
            forecastPoints: points
        )
    }

    func allAccountShortfalls() -> (shortAccounts: [AccountShortfallInfo], totalGapBase: Double) {
        let infos = accounts.map { forecast(for: $0) }
        let short = infos.filter { $0.isShort }
        return (short, short.reduce(0) { $0 + $1.shortfallAmountInBaseCurrency })
    }

    // MARK: - Report Computations

    func sixMonthSeries(endingAt monthDate: Date) -> [SixMonthPoint] {
        var list: [SixMonthPoint] = []
        for i in (0..<6).reversed() {
            guard let mDate = calendar.date(byAdding: .month, value: -i, to: monthDate) else { continue }
            let mNum = calendar.component(.month, from: mDate)
            let isCurrent = calendar.isDate(mDate, equalTo: Date(), toGranularity: .month)
            list.append(SixMonthPoint(
                id: "\(calendar.component(.year, from: mDate))-\(mNum)",
                monthDate: mDate,
                label: "\(mNum)月",
                spent: monthlyExpense(for: mDate),
                projected: isCurrent ? remainingRecurringTotal(inMonthOf: mDate).amount : 0,
                income: monthlyIncome(for: mDate),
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
            return CategoryBreakdownPoint(id: catID, category: category(for: catID), amount: sum, percentage: sum / total, count: items.count)
        }
        .sorted { $0.amount > $1.amount }
    }

    func merchantRankings(for date: Date, isYearly: Bool) -> [MerchantRankingItem] {
        let source = isYearly ? transactions(inYearOf: date) : transactions(inMonthOf: date)
        let expenses = source.filter { $0.kind == .expense }
        let grouped = Dictionary(grouping: expenses) { ($0.merchantName?.isEmpty == false ? $0.merchantName! : $0.title) }
        var raw: [(name: String, brandID: String?, hex: String, amount: Double, count: Int)] = grouped.map { name, items in
            let sum = items.reduce(0) { $0 + toBase($1.amount, currency: $1.currency) }
            let bid = items.compactMap(\.brandID).first
            let hex = bid != nil ? BrandCatalog.accentHex(for: bid) : category(for: items.first?.categoryID ?? "").colorHex
            return (name, bid, hex, sum, items.count)
        }
        raw.sort { $0.amount > $1.amount }
        let maxAmt = max(raw.first?.amount ?? 1, 1)
        return raw.prefix(8).map {
            MerchantRankingItem(id: $0.name, name: $0.name, brandID: $0.brandID, accentHex: $0.hex, amount: $0.amount, count: $0.count, shareOfTop: $0.amount / maxAmt)
        }
    }

    // MARK: - Network, AI Receipt Scan & MCP Sync Actions

    @MainActor
    func refreshExchangeRates() async {
        guard settings.networkEnabled else {
            showToast("当前已关闭联网，无法更新汇率", isWarning: true)
            return
        }
        isRefreshingRates = true
        defer { isRefreshingRates = false }
        exchangeRates = await ExchangeRateService.fetchLatestRatesToCNY(fallback: exchangeRates)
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

        // Detect natural-language single/multi-transaction bookkeeping input first!
        if ReceiptScannerService.looksLikeBookkeepingInput(trimmed) {
            isAssistantLoading = true
            let parsedList = await ReceiptScannerService.parseNaturalLanguageTransactions(text: trimmed, snapshot: makeSnapshot())
            isAssistantLoading = false
            if !parsedList.isEmpty {
                let usedAI = parsedList.first?.usedAI == true
                let header = parsedList.count > 1
                    ? (usedAI ? "DeepSeek V4.1 Flash 已为你拆出 \(parsedList.count) 笔账单：" : "本地识别出 \(parsedList.count) 笔账单：")
                    : (usedAI ? "DeepSeek V4.1 Flash 已识别这笔账单：" : "本地识别出这笔账单：")
                assistantMessages.append(AssistantMessage(isUser: false, text: header, parsedReceipts: parsedList))
                return
            }
        }

        if settings.useAIAssistant && settings.networkEnabled && !settings.aiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            isAssistantLoading = true
            let summary = LocalAssistantEngine.ledgerSummaryContext(store: self)
            let reply = await AIAssistantClient.askChat(settings: settings, ledgerContext: summary, question: trimmed)
            isAssistantLoading = false
            assistantMessages.append(AssistantMessage(isUser: false, text: reply))
        } else {
            let reply = LocalAssistantEngine.answer(question: trimmed, store: self)
            assistantMessages.append(AssistantMessage(isUser: false, text: reply))
        }
    }

    @MainActor
    func scanReceiptInAssistant(image: UIImage, autoSave: Bool = false) async {
        assistantMessages.append(AssistantMessage(isUser: true, text: "已上传账单截图，请帮我识别并记账"))
        isAssistantLoading = true
        let parsedList = await ReceiptScannerService.parseReceipts(image: image, snapshot: makeSnapshot())
        isAssistantLoading = false

        guard !parsedList.isEmpty else {
            assistantMessages.append(AssistantMessage(isUser: false, text: "未能从图片中识别到有效金额，可以换一张更清晰的账单截图，或直接手动记一笔。"))
            return
        }

        let usedAI = parsedList.first?.usedAI == true
        var msg = AssistantMessage(
            isUser: false,
            text: usedAI
                ? "DeepSeek V4.1 Flash 原生看图识别出 \(parsedList.count) 笔账单："
                : "已通过本地视觉识图提取 \(parsedList.count) 笔账单（配置 DeepSeek API Key 可开启 V4.1 Flash 原生看图）：",
            parsedReceipts: parsedList,
            savedReceiptIDs: []
        )
        if autoSave {
            for r in parsedList {
                commitParsedReceipt(r)
                msg.savedReceiptIDs.insert(r.id)
            }
        }
        assistantMessages.append(msg)
    }

    func commitParsedReceipt(_ parsed: ParsedReceiptResult, messageID: UUID? = nil) {
        let tx = TransactionRecord(
            kind: parsed.kind,
            amount: parsed.amount,
            currency: parsed.currency,
            date: parsed.date,
            categoryID: parsed.categoryID,
            accountID: parsed.accountID,
            title: parsed.title,
            merchantName: parsed.merchantName,
            brandID: parsed.brandID,
            note: parsed.note
        )
        addTransaction(tx)
        if let mid = messageID, let idx = assistantMessages.firstIndex(where: { $0.id == mid }) {
            assistantMessages[idx].savedReceiptIDs.insert(parsed.id)
        }
        showToast("已一键入账：\(tx.title) \(formatAmount(tx.amount, currency: tx.currency, forceVisible: true))")
    }

    func commitAllParsedReceipts(in messageID: UUID) {
        guard let idx = assistantMessages.firstIndex(where: { $0.id == messageID }) else { return }
        let unsaved = assistantMessages[idx].parsedReceipts.filter { !assistantMessages[idx].savedReceiptIDs.contains($0.id) }
        guard !unsaved.isEmpty else { return }
        for r in unsaved {
            let tx = TransactionRecord(
                kind: r.kind,
                amount: r.amount,
                currency: r.currency,
                date: r.date,
                categoryID: r.categoryID,
                accountID: r.accountID,
                title: r.title,
                merchantName: r.merchantName,
                brandID: r.brandID,
                note: r.note
            )
            addTransaction(tx)
            assistantMessages[idx].savedReceiptIDs.insert(r.id)
        }
        showToast("已一次性入账 \(unsaved.count) 笔账单")
    }

    @MainActor
    func handleDeepLink(_ url: URL) async {
        guard url.scheme?.lowercased() == "jizhang" else { return }
        let host = url.host?.lowercased()
        if host == "add" {
            pendingQuickAddRequested = true
            return
        }
        if host == "scan" {
            if let clipImg = UIPasteboard.general.image {
                let list = await ReceiptScannerService.parseReceipts(image: clipImg, snapshot: makeSnapshot())
                if !list.isEmpty {
                    for r in list { commitParsedReceipt(r) }
                } else {
                    pendingShortcutScanRequested = true
                    showToast("剪贴板图片未识别到金额，请重试", isWarning: true)
                }
            } else {
                pendingShortcutScanRequested = true
            }
        }
    }

    @MainActor
    func syncWithMCPServer(silent: Bool = false) async {
        guard settings.networkEnabled else {
            if !silent { showToast("请先开启「允许联网」", isWarning: true) }
            return
        }
        guard !settings.mcpServerURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            if !silent { showToast("请先填写 MCP 服务器地址", isWarning: true) }
            return
        }
        isSyncingMCP = true
        defer { isSyncingMCP = false }

        let result = await MCPCloudSyncService.sync(
            localSnapshot: makeSnapshot(),
            serverURL: settings.mcpServerURL,
            token: settings.mcpAuthToken
        )
        switch result {
        case .success(let merged):
            // Merge remote agent transactions cleanly without losing local settings
            var existingIDs = Set(transactions.map(\.id))
            var addedCount = 0
            for remoteTx in merged.transactions where !existingIDs.contains(remoteTx.id) {
                transactions.append(remoteTx)
                existingIDs.insert(remoteTx.id)
                addedCount += 1
            }
            if addedCount > 0 {
                transactions.sort { $0.date > $1.date }
            }
            settings.mcpLastSyncedAt = Date()
            Self.saveSnapshotToDisk(makeSnapshot())
            if !silent {
                showToast(addedCount > 0 ? "MCP 同步成功，拉取 \(addedCount) 笔 Agent 新增记录" : "MCP 云端同步完成，数据已是最新")
            }
        case .failure(let err):
            if !silent {
                showToast("MCP 同步失败：\(err.localizedDescription)", isWarning: true)
            }
        }
    }
}
