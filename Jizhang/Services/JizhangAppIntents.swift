import Foundation
import AppIntents
import UIKit
import WidgetKit

extension Notification.Name {
    static let jizhangLedgerDidUpdateExternally = Notification.Name("com.xinyunhang.jizhang.ledgerDidUpdateExternally")
}

/// iOS 快捷指令动作：「AI 识图一键记账」
/// 可与系统「截屏」组合并绑定背敲两下 / Action Button，随时随地一键识图自动入账。
struct ScanReceiptAppIntent: AppIntent {
    static var title: LocalizedStringResource = "AI 识图一键记账"
    static var description = IntentDescription("识别账单截图或消费小票（调用 Apple 视觉 + DeepSeek API），并自动记入账本。")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "账单截图或照片", supportedTypeIdentifiers: ["public.image"])
    var imageFile: IntentFile?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let uiImage: UIImage?
        if let file = imageFile {
            uiImage = UIImage(data: file.data)
        } else {
            uiImage = await MainActor.run { UIPasteboard.general.image }
        }

        guard let image = uiImage else {
            return .result(dialog: "没有获取到图片。请在快捷指令里把「截屏」或「选取照片」的输出传给本动作。")
        }

        let snapshot = LedgerStore.loadSnapshotFromDisk()
        let parsed = await ReceiptScannerService.parseReceipt(image: image, snapshot: snapshot)

        guard parsed.amount > 0 else {
            return .result(dialog: "未能从图片中识别出有效金额，请换一张更清晰的账单截图重试。")
        }

        var updated = snapshot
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
            note: parsed.note.isEmpty ? "快捷指令识图" : parsed.note
        )
        updated.transactions.insert(tx, at: 0)
        updated.transactions.sort { $0.date > $1.date }

        if let accID = tx.accountID, let idx = updated.accounts.firstIndex(where: { $0.id == accID }) {
            let rateFrom = updated.exchangeRates[tx.currency.rawValue] ?? tx.currency.defaultRateToCNY
            let rateTo = updated.exchangeRates[updated.accounts[idx].currency.rawValue] ?? updated.accounts[idx].currency.defaultRateToCNY
            let delta = rateTo > 0 ? (tx.amount * rateFrom / rateTo) : tx.amount
            if tx.kind == .expense {
                updated.accounts[idx].balance -= delta
            } else if tx.kind == .income {
                updated.accounts[idx].balance += delta
            }
        }

        LedgerStore.saveSnapshotToDisk(updated)

        // Optional background MCP sync if configured
        if updated.settings.mcpAutoSync && !updated.settings.mcpServerURL.isEmpty {
            _ = await MCPCloudSyncService.sync(
                localSnapshot: updated,
                serverURL: updated.settings.mcpServerURL,
                token: updated.settings.mcpAuthToken
            )
        }

        await MainActor.run {
            NotificationCenter.default.post(name: .jizhangLedgerDidUpdateExternally, object: nil)
            WidgetCenter.shared.reloadAllTimelines()
        }

        let catName = updated.categories.first(where: { $0.id == tx.categoryID })?.name ?? "其他"
        let sign = tx.kind == .income ? "+" : "-"
        let modeTag = parsed.usedAI ? "DeepSeek" : "本地识图"
        return .result(dialog: "已通过 \(modeTag) 自动记账：\(tx.title) \(sign)\(tx.currency.symbol)\(String(format: "%.2f", tx.amount))（\(catName)）")
    }
}

struct JizhangShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ScanReceiptAppIntent(),
            phrases: [
                "用\(.applicationName)识图记账",
                "\(.applicationName)一键识图记账",
                "使用\(.applicationName)识别截图记账"
            ],
            shortTitle: "AI 识图记账",
            systemImageName: "camera.viewfinder"
        )
    }
}
