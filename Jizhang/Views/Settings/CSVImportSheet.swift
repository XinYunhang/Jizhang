import SwiftUI
import UniformTypeIdentifiers

struct CSVImportSheet: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var showFileImporter = false
    @State private var preview: CSVImportPreview?
    @State private var errorMessage: String?
    @State private var adjustBalances = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    if let preview {
                        previewContent(preview)
                    } else {
                        guideCard
                    }

                    if let errorMessage {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(AppTheme.expenseCoral)
                            Text(errorMessage)
                                .font(.system(size: 13))
                                .foregroundStyle(AppTheme.expenseCoral)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(AppTheme.expenseCoral.opacity(0.10))
                        )
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("导入微信 / 支付宝账单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                }
                if preview != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("重选文件") {
                            showFileImporter = true
                        }
                    }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.commaSeparatedText, .plainText],
                allowsMultipleSelection: false
            ) { result in
                handleFileSelection(result)
            }
        }
    }

    private var guideCard: some View {
        VStack(spacing: 18) {
            VStack(spacing: 10) {
                HStack(spacing: 14) {
                    BrandIconView(brandID: "wechat", fallbackSymbol: "message.fill", fallbackHex: "#07C160", size: 46, cornerRadius: 12)
                    BrandIconView(brandID: "alipay", fallbackSymbol: "creditcard.fill", fallbackHex: "#1677FF", size: 46, cornerRadius: 12)
                }
                .padding(.top, 8)

                Text("一键导入微信 / 支付宝 CSV 账单")
                    .font(.system(size: 18, weight: .bold))
                Text("自动识别 UTF-8 与 GB18030 编码、跳过表头说明行、自动匹配品牌图标与分类，并自动跳过已存在的重复账单。")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
            .padding(18)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )

            VStack(alignment: .leading, spacing: 12) {
                Text("如何导出账单 CSV？")
                    .font(.system(size: 14, weight: .semibold))
                guideStep(num: "1", title: "微信支付", detail: "我 -> 服务 -> 钱包 -> 账单 -> 常见问题 -> 下载账单 -> 用于个人对账（导出解压得到 .csv）")
                guideStep(num: "2", title: "支付宝", detail: "我的 -> 账单 -> 右上角「…」-> 开具交易流水证明 -> 用于个人对账（导出得到 .csv）")
                guideStep(num: "3", title: "导入前预览", detail: "选择文件后可先核对收支笔数、金额和品牌匹配结果，再决定是否同步扣减当前账户余额。")
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )

            Button {
                showFileImporter = true
            } label: {
                Label("选择微信 / 支付宝 CSV 文件", systemImage: "doc.badge.plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(AppTheme.incomeGreen))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    private func guideStep(num: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(num)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Circle().fill(AppTheme.incomeGreen))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func previewContent(_ preview: CSVImportPreview) -> some View {
        // Source & summary card
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                if let bid = preview.source.brandID {
                    BrandIconView(brandID: bid, fallbackSymbol: "doc.text.fill", fallbackHex: "#1F9D55", size: 36, cornerRadius: 9)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(preview.source.rawValue)账单预览")
                        .font(.system(size: 16, weight: .bold))
                    Text(preview.fileName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text("新增 \(preview.newRecords.count) 笔")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.incomeGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(AppTheme.incomeGreen.opacity(0.14)))
            }

            HStack(spacing: 12) {
                summaryMetric(
                    title: "支出 (\(preview.expenseCount) 笔)",
                    value: store.formatAmount(preview.totalExpense, currency: .cny, forceVisible: true),
                    color: AppTheme.expenseCoral
                )
                summaryMetric(
                    title: "收入 (\(preview.incomeCount) 笔)",
                    value: store.formatAmount(preview.totalIncome, currency: .cny, forceVisible: true),
                    color: AppTheme.incomeGreen
                )
            }

            HStack(spacing: 14) {
                Label("已自动去重 \(preview.duplicateCount) 笔", systemImage: "checkmark.shield")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                if preview.skippedNonLedgerCount > 0 {
                    Label("忽略不计收支 \(preview.skippedNonLedgerCount) 笔", systemImage: "line.3.horizontal.decrease.circle")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            Toggle(isOn: $adjustBalances) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("同步更新账户余额")
                        .font(.system(size: 14, weight: .medium))
                    Text("导入历史账单建议关闭（避免重复扣除当前已知余额）")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .tint(AppTheme.incomeGreen)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )

        if !preview.newRecords.isEmpty {
            Button {
                store.importTransactionsBatch(preview.newRecords, adjustBalances: adjustBalances)
                store.showToast("已成功导入 \(preview.newRecords.count) 笔\(preview.source.rawValue)账单")
                dismiss()
            } label: {
                Text("确认一键导入 \(preview.newRecords.count) 笔账单")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(AppTheme.incomeGreen))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 10) {
                Text("账单明细预览（展示前 \(min(preview.newRecords.count, 40)) 笔）")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)

                VStack(spacing: 0) {
                    ForEach(Array(preview.newRecords.prefix(40).enumerated()), id: \.element.id) { idx, tx in
                        let cat = store.category(for: tx.categoryID)
                        let acc = store.account(for: tx.accountID)
                        HStack(spacing: 10) {
                            BrandIconView(
                                brandID: tx.brandID,
                                fallbackSymbol: cat.sfSymbol,
                                fallbackHex: cat.colorHex,
                                size: 32,
                                cornerRadius: 8
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tx.title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .lineLimit(1)
                                Text("\(store.formattedDateTime(tx.date)) · \(cat.name)\(acc != nil ? " · \(acc!.name)" : "")")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text(tx.kind == .income
                                 ? "+\(store.formatAmount(tx.amount, currency: tx.currency, forceVisible: true))"
                                 : "-\(store.formatAmount(tx.amount, currency: tx.currency, forceVisible: true))")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(tx.kind == .income ? AppTheme.incomeGreen : AppTheme.expenseCoral)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)

                        if idx < min(preview.newRecords.count, 40) - 1 {
                            Divider().padding(.leading, 56)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }
        } else {
            Text("该文件中的记录已全部存在于账本中，无需重复导入。")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .padding(.vertical, 20)
        }
    }

    private func summaryMetric(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(color.opacity(0.08))
        )
    }

    private func handleFileSelection(_ result: Result<[URL], Error>) {
        errorMessage = nil
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                preview = try CSVBillImporter.parse(fileURL: url, snapshot: store.makeSnapshot())
            } catch {
                preview = nil
                errorMessage = error.localizedDescription
            }
        case .failure(let err):
            errorMessage = err.localizedDescription
        }
    }
}
