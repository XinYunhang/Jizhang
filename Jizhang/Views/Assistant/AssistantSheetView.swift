import SwiftUI
import PhotosUI
import UIKit

struct AssistantSheetView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var inputText: String = ""
    @State private var pickedPhoto: PhotosPickerItem? = nil

    private let quickPrompts = [
        "早饭煎饼 12 微信，瑞幸 12.9 支付宝",
        "这个月花了多少?",
        "预算还剩多少?",
        "钱都花在哪儿了?",
        "周期账单和缺口情况?",
    ]

    private var modeSubtitle: String {
        if store.settings.useAIAssistant && store.settings.networkEnabled && !store.settings.aiAPIKey.isEmpty {
            if store.settings.aiProvider == .deepseek && store.settings.aiModelID == "deepseek-flash" {
                return "DeepSeek V4.1 Flash (deepseek-flash) · 原生看图"
            }
            return "\(store.settings.aiProvider.rawValue) · \(store.settings.aiModelID)"
        }
        return "DeepSeek V4.1 Flash（未填 Key 时用本机问答 + 视觉识图）"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 14) {
                Button { dismiss() } label: {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                        .frame(width: 42, height: 42)
                }
                .glassEffect(.regular.interactive(), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("AI 记账助手")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                    Text(modeSubtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        .lineLimit(1)
                }

                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 10)

            // Conversation stream
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(store.assistantMessages) { msg in
                            VStack(alignment: msg.isUser ? .trailing : .leading, spacing: 8) {
                                HStack {
                                    if msg.isUser { Spacer(minLength: 48) }
                                    Text(msg.text)
                                        .font(.system(size: 15))
                                        .lineSpacing(4)
                                        .foregroundStyle(msg.isUser ? (colorScheme == .dark ? .black : .white) : AppTheme.primaryInk(colorScheme))
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 12)
                                        .background(
                                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                                .fill(msg.isUser ? AppTheme.primaryInk(colorScheme) : AppTheme.cardSurface(colorScheme))
                                        )
                                        .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
                                    if !msg.isUser { Spacer(minLength: 36) }
                                }

                                // Interactive One-Tap / Multi-Item Receipt Cards
                                if !msg.parsedReceipts.isEmpty {
                                    let unsavedCount = msg.parsedReceipts.filter { !msg.savedReceiptIDs.contains($0.id) }.count

                                    ForEach(msg.parsedReceipts) { receipt in
                                        parsedReceiptCard(
                                            receipt,
                                            messageID: msg.id,
                                            isSaved: msg.savedReceiptIDs.contains(receipt.id)
                                        )
                                    }

                                    if msg.parsedReceipts.count > 1 && unsavedCount > 0 {
                                        Button {
                                            store.commitAllParsedReceipts(in: msg.id)
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: "checkmark.circle.fill")
                                                Text("全部一键入账（\(unsavedCount) 笔）")
                                            }
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(.white)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 42)
                                            .background(Capsule().fill(AppTheme.incomeGreen))
                                        }
                                        .buttonStyle(.plain)
                                        .padding(.trailing, 24)
                                    }
                                }
                            }
                            .id(msg.id)
                        }

                        if store.isAssistantLoading {
                            HStack {
                                HStack(spacing: 8) {
                                    ProgressView()
                                    Text("DeepSeek V4.1 Flash 正在识别分析...")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 18).fill(AppTheme.cardSurface(colorScheme)))
                                Spacer()
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                }
                .onChange(of: store.assistantMessages.count) { _, _ in
                    if let last = store.assistantMessages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            // Quick Prompt Chips + Clipboard Scan Shortcut
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        if let clip = UIPasteboard.general.image {
                            Task { await store.scanReceiptInAssistant(image: clip) }
                        } else {
                            store.showToast("剪贴板里暂时没有截图", isWarning: true)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "doc.on.clipboard")
                            Text("识别剪贴板截图")
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(AppTheme.budgetAccent))
                    }
                    .buttonStyle(.plain)

                    ForEach(quickPrompts, id: \.self) { q in
                        Button {
                            Task { await store.askAssistant(q) }
                        } label: {
                            Text(q)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(Capsule().fill(AppTheme.cardSurface(colorScheme)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
            }

            // Bottom Input Bar with Photo Scan Button
            HStack(spacing: 10) {
                PhotosPicker(selection: $pickedPhoto, matching: .images) {
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(AppTheme.cardSurface(colorScheme)))
                }

                TextField("一句话记多笔，或问账本...", text: $inputText)
                    .font(.system(size: 15))
                    .padding(.horizontal, 16)
                    .frame(height: 46)
                    .background(Capsule().fill(AppTheme.cardSurface(colorScheme)))
                    .submitLabel(.send)
                    .onSubmit { send() }

                Button { send() } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(colorScheme == .dark ? .black : .white)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(AppTheme.primaryInk(colorScheme)))
                }
                .buttonStyle(.plain)
                .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .padding(.top, 4)
        }
        .background(AppTheme.pageBackground(colorScheme))
        .onChange(of: pickedPhoto) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await store.scanReceiptInAssistant(image: img)
                }
                pickedPhoto = nil
            }
        }
    }

    private func parsedReceiptCard(_ receipt: ParsedReceiptResult, messageID: UUID, isSaved: Bool) -> some View {
        let cat = store.category(for: receipt.categoryID)
        let acc = store.account(for: receipt.accountID)
        let isIncome = receipt.kind == .income

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                BrandIconView(brandID: receipt.brandID, fallbackSymbol: cat.sfSymbol, fallbackHex: cat.colorHex, size: 42, cornerRadius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(receipt.title).font(.system(size: 15, weight: .bold))
                    Text("\(cat.name) · \(store.formattedDateTime(receipt.date))\(acc != nil ? " · \(acc!.name)" : "")")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text(store.formatAmount(isIncome ? receipt.amount : -receipt.amount, currency: receipt.currency, forceVisible: true, signed: true))
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isIncome ? AppTheme.incomeGreen : AppTheme.expenseCoral)
            }

            if isSaved {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(AppTheme.incomeGreen)
                    Text("已记入账本").font(.system(size: 13, weight: .semibold)).foregroundStyle(AppTheme.incomeGreen)
                }
            } else {
                Button {
                    store.commitParsedReceipt(receipt, messageID: messageID)
                } label: {
                    Text("确认入账")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Capsule().fill(AppTheme.budgetAccent))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
        .padding(.trailing, 24)
    }

    private func send() {
        let q = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        inputText = ""
        Task { await store.askAssistant(q) }
    }
}
