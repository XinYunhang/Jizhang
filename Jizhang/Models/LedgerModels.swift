import Foundation
import SwiftUI

// MARK: - Currency

enum CurrencyCode: String, Codable, CaseIterable, Identifiable, Hashable {
    case cny = "CNY"
    case usd = "USD"
    case eur = "EUR"
    case gbp = "GBP"
    case hkd = "HKD"
    case jpy = "JPY"
    case tryLira = "TRY"
    case usdt = "USDT"
    case usdc = "USDC"
    case btc = "BTC"
    case eth = "ETH"
    case sol = "SOL"
    case bnb = "BNB"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .cny: return "¥"
        case .usd: return "$"
        case .eur: return "€"
        case .gbp: return "£"
        case .hkd: return "HK$"
        case .jpy: return "JPY "
        case .tryLira: return "₺"
        case .usdt: return "USDT "
        case .usdc: return "USDC "
        case .btc: return "₿"
        case .eth: return "Ξ"
        case .sol: return "SOL "
        case .bnb: return "BNB "
        }
    }

    var chineseName: String {
        switch self {
        case .cny: return "人民币"
        case .usd: return "美元"
        case .eur: return "欧元"
        case .gbp: return "英镑"
        case .hkd: return "港币"
        case .jpy: return "日元"
        case .tryLira: return "土耳其里拉"
        case .usdt: return "泰达币"
        case .usdc: return "USD Coin"
        case .btc: return "比特币"
        case .eth: return "以太坊"
        case .sol: return "Solana"
        case .bnb: return "币安币"
        }
    }

    var shortPillTitle: String {
        switch self {
        case .cny: return "¥ 人民币"
        case .usd: return "$ 美元"
        case .eur: return "€ 欧元"
        case .gbp: return "£ 英镑"
        case .hkd: return "HK$ 港币"
        case .jpy: return "JPY 日元"
        case .tryLira: return "₺ 土耳其里拉"
        default: return rawValue
        }
    }

    var isCrypto: Bool {
        switch self {
        case .usdt, .usdc, .btc, .eth, .sol, .bnb: return true
        default: return false
        }
    }

    var defaultRateToCNY: Double {
        switch self {
        case .cny: return 1.0
        case .usd: return 6.674
        case .eur: return 7.219
        case .gbp: return 8.661
        case .hkd: return 0.852
        case .jpy: return 0.0415
        case .tryLira: return 0.1311
        case .usdt: return 6.671
        case .usdc: return 6.673
        case .btc: return 628_400.0
        case .eth: return 18_920.0
        case .sol: return 1_045.0
        case .bnb: return 4_320.0
        }
    }

    static var fiatCases: [CurrencyCode] { allCases.filter { !$0.isCrypto } }
    static var cryptoCases: [CurrencyCode] { allCases.filter { $0.isCrypto } }
}

// MARK: - Account

enum AccountKind: String, Codable, CaseIterable, Identifiable {
    case debit = "储蓄卡"
    case credit = "信用卡"
    case wallet = "钱包"
    case virtualCard = "虚拟卡"
    case storeCredit = "Apple Store"
    case debt = "欠款"

    var id: String { rawValue }
}

struct Account: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var kind: AccountKind
    var last4: String = ""
    var currency: CurrencyCode = .cny
    var balance: Double
    var brandID: String? = nil
    var primaryHex: String
    var secondaryHex: String
    var countsTowardNetWorth: Bool = true
    var isLightCardText: Bool = true
    var sortOrder: Int = 0

    var subtitleDisplay: String {
        last4.isEmpty ? kind.rawValue : "\(kind.rawValue) · \(last4)"
    }
}

// MARK: - Category

enum TransactionKind: String, Codable, CaseIterable, Identifiable {
    case expense = "支出"
    case income = "收入"
    case transfer = "转账"

    var id: String { rawValue }
}

struct CategoryItem: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var kind: TransactionKind
    var sfSymbol: String
    var colorHex: String
    var sortOrder: Int
}

// MARK: - Transaction

struct TransactionRecord: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var kind: TransactionKind
    var amount: Double
    var currency: CurrencyCode = .cny
    var date: Date
    var categoryID: String
    var accountID: UUID?
    var toAccountID: UUID? = nil
    var title: String
    var merchantName: String? = nil
    var brandID: String? = nil
    var note: String = ""
    var recurringBillID: UUID? = nil
    var isAutoCharged: Bool = false
}

// MARK: - Recurring Bill

enum BillingCycle: String, Codable, CaseIterable, Identifiable {
    case weekly = "每周"
    case monthly = "每月"
    case quarterly = "每季"
    case yearly = "每年"

    var id: String { rawValue }

    var monthlyMultiplier: Double {
        switch self {
        case .weekly: return 52.0 / 12.0
        case .monthly: return 1.0
        case .quarterly: return 1.0 / 3.0
        case .yearly: return 1.0 / 12.0
        }
    }

    func nextDate(after date: Date, calendar: Calendar = .current) -> Date {
        switch self {
        case .weekly: return calendar.date(byAdding: .day, value: 7, to: date) ?? date
        case .monthly: return calendar.date(byAdding: .month, value: 1, to: date) ?? date
        case .quarterly: return calendar.date(byAdding: .month, value: 3, to: date) ?? date
        case .yearly: return calendar.date(byAdding: .year, value: 1, to: date) ?? date
        }
    }
}

enum RecurringStatus: String, Codable, CaseIterable {
    case active = "在扣"
    case paused = "已暂停"
    case cancelled = "已取消"
}

struct BillPaymentLog: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var amount: Double
    var currency: CurrencyCode
    var statusLabel: String = "已扣"
}

struct RecurringBill: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var subtitle: String = ""
    var brandID: String? = nil
    var amount: Double
    var currency: CurrencyCode = .usd
    var cycle: BillingCycle = .monthly
    var startDate: Date
    var nextDueDate: Date
    var accountID: UUID?
    var categoryID: String = "sub"
    var status: RecurringStatus = .active
    var autoRecord: Bool = true
    var remindDaysBefore: Int = 1
    var accentHex: String = "#C96442"
    var paidHistory: [BillPaymentLog] = []
}

// MARK: - QuickLog (kept for JSON backward compatibility)

struct QuickLogTemplate: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var amount: Double
    var categoryID: String
    var accountID: UUID?
    var merchantName: String? = nil
    var brandID: String? = nil
}

// MARK: - AI Provider & Receipt Parse Result

enum AIProviderKind: String, Codable, CaseIterable, Identifiable {
    case deepseek = "DeepSeek"
    case openaiCompatible = "OpenAI 兼容"
    case gemini = "Gemini"

    var id: String { rawValue }

    var defaultBaseURL: String {
        switch self {
        case .deepseek: return "https://api.deepseek.com"
        case .openaiCompatible: return "https://api.openai.com"
        case .gemini: return "https://generativelanguage.googleapis.com"
        }
    }

    var defaultModelID: String {
        switch self {
        case .deepseek: return "deepseek-flash"
        case .openaiCompatible: return "gpt-4o-mini"
        case .gemini: return "gemini-2.5-flash"
        }
    }
}

struct ParsedReceiptResult: Identifiable, Hashable {
    let id: UUID = UUID()
    var kind: TransactionKind
    var amount: Double
    var currency: CurrencyCode
    var title: String
    var merchantName: String?
    var categoryID: String
    var accountID: UUID?
    var brandID: String?
    var date: Date
    var note: String
    var rawOCRText: String
    var usedAI: Bool
}

// MARK: - Settings & Snapshot

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system = "跟随系统"
    case light = "浅色"
    case dark = "深色"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct AppSettings: Codable, Equatable {
    var monthlyBudget: Double = 5_000.0
    var baseCurrency: CurrencyCode = .cny
    var autoRecordRecurring: Bool = true
    var billingStartDate: Date = Calendar.current.startOfDay(for: Date())
    var reminderEnabled: Bool = true
    var reminderHour: Int = 9
    var reminderMinute: Int = 0
    var defaultRemindDaysBefore: Int = 1
    var networkEnabled: Bool = true
    var autoUpdateRatesOnLaunch: Bool = true

    // AI Assistant (Default: DeepSeek V4.1 Flash -> deepseek-flash)
    var aiProvider: AIProviderKind = .deepseek
    var aiBaseURL: String = "https://api.deepseek.com"
    var aiAPIKey: String = ""
    var useAIAssistant: Bool = true
    var aiModelID: String = "deepseek-flash"

    // Free Cloudflare Workers MCP Cloud Sync
    var mcpServerURL: String = ""
    var mcpAuthToken: String = ""
    var mcpAutoSync: Bool = false
    var mcpLastSyncedAt: Date? = nil

    // Appearance & Privacy
    var appearanceMode: AppearanceMode = .system
    var hideAllAmounts: Bool = false
    var cardFilmEnabled: Bool = true
    var hapticsEnabled: Bool = true

    var reminderTimeString: String {
        String(format: "%02d:%02d", reminderHour, reminderMinute)
    }
}

struct LedgerSnapshot: Codable {
    var version: Int = 2
    var exportedAt: Date = Date()
    var accounts: [Account]
    var categories: [CategoryItem]
    var transactions: [TransactionRecord]
    var recurringBills: [RecurringBill]
    var quickLogs: [QuickLogTemplate]
    var exchangeRates: [String: Double]
    var ratesUpdatedAt: Date
    var settings: AppSettings
}

// MARK: - Assistant Chat Message

struct AssistantMessage: Identifiable, Hashable {
    let id: UUID = UUID()
    let isUser: Bool
    let text: String
    var parsedReceipts: [ParsedReceiptResult] = []
    var savedReceiptIDs: Set<UUID> = []
    let timestamp: Date = Date()
}
