import SwiftUI

struct SearchLedgerView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var onOpenAssistant: () -> Void

    @State private var query: String = ""
    @State private var selectedBill: RecurringBill? = nil
    @State private var editingTransaction: TransactionRecord? = nil

    private var matchingTransactions: [TransactionRecord] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return Array(store.transactions.prefix(15)) }
        return store.transactions.filter { tx in
            tx.title.lowercased().contains(q)
            || (tx.merchantName?.lowercased().contains(q) ?? false)
            || tx.note.lowercased().contains(q)
            || store.category(for: tx.categoryID).name.lowercased().contains(q)
            || (store.account(for: tx.accountID)?.name.lowercased().contains(q) ?? false)
        }
    }

    private var matchingBills: [RecurringBill] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return Array(store.activeRecurringBills.prefix(5)) }
        return store.recurringBills.filter {
            $0.name.lowercased().contains(q) || $0.subtitle.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Shortcut banner to AI Ledger Assistant
                    Button {
                        onOpenAssistant()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(RoundedRectangle(cornerRadius: 12).fill(AppTheme.budgetAccent))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("问问 AI 账本助手")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                Text("例如「这个月咖啡花了多少」「预算还剩多少」")
                                    .font(.system(size: 12))
                                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
                    }
                    .buttonStyle(.plain)

                    if !matchingBills.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("周期账单 (\(matchingBills.count))")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            ForEach(matchingBills) { bill in
                                Button {
                                    selectedBill = bill
                                } label: {
                                    TornTicketBillRow(bill: bill)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text(query.isEmpty ? "最近流水" : "匹配流水 (\(matchingTransactions.count))")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))

                        if matchingTransactions.isEmpty {
                            Text("没有找到匹配的账单记录")
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 32)
                        } else {
                            ForEach(matchingTransactions) { tx in
                                Button {
                                    editingTransaction = tx
                                } label: {
                                    TornTicketTransactionRow(transaction: tx)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 120)
            }
            .background(AppTheme.pageBackground(colorScheme))
            .navigationTitle("搜索账本")
            .searchable(text: $query, prompt: "搜索流水、商户、订阅、备注...")
            .sheet(item: $selectedBill) { bill in
                BillDetailView(billID: bill.id)
            }
            .sheet(item: $editingTransaction) { tx in
                TransactionEditorSheet(transaction: tx)
            }
        }
    }
}
