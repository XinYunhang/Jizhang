import SwiftUI

// MARK: - Reusable Chinese Date + Hour/Minute Wheel Sheet

struct ChineseDateTimePickerSheet: View {
    @Binding var date: Date
    @Environment(\.dismiss) private var dismiss

    enum Step: String, CaseIterable {
        case date = "选择日期"
        case time = "选择时间"
    }

    @State private var step: Step = .date
    @State private var lastDayComponent: DateComponents = Calendar.current.dateComponents([.year, .month, .day], from: Date())

    private var formattedSummary: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "M月d日 HH:mm"
        return df.string(from: date)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("步骤", selection: $step) {
                    Text("日期").tag(Step.date)
                    Text("时间 (\(timeOnlyText))").tag(Step.time)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 18)
                .padding(.top, 6)

                if step == .date {
                    DatePicker(
                        "记账日期",
                        selection: $date,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .environment(\.locale, Locale(identifier: "zh_CN"))
                    .padding(.horizontal, 14)
                    .onChange(of: date) { _, newVal in
                        let newDay = Calendar.current.dateComponents([.year, .month, .day], from: newVal)
                        if newDay != lastDayComponent {
                            lastDayComponent = newDay
                            withAnimation(.easeInOut(duration: 0.22)) {
                                step = .time
                            }
                        }
                    }
                } else {
                    VStack(spacing: 10) {
                        Text("滑动选择具体时分（默认当前时间）")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)

                        DatePicker(
                            "具体时间",
                            selection: $date,
                            displayedComponents: .hourAndMinute
                        )
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .environment(\.locale, Locale(identifier: "zh_CN"))
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 16)

                        Button {
                            let now = Date()
                            let cal = Calendar.current
                            let dayComps = cal.dateComponents([.year, .month, .day], from: date)
                            let timeComps = cal.dateComponents([.hour, .minute], from: now)
                            var merged = DateComponents()
                            merged.year = dayComps.year
                            merged.month = dayComps.month
                            merged.day = dayComps.day
                            merged.hour = timeComps.hour
                            merged.minute = timeComps.minute
                            if let updated = cal.date(from: merged) {
                                date = updated
                            }
                        } label: {
                            Label("恢复当前时刻", systemImage: "clock.arrow.circlepath")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(AppTheme.budgetAccent)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(AppTheme.budgetAccent.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }
            }
            .onAppear {
                lastDayComponent = Calendar.current.dateComponents([.year, .month, .day], from: date)
            }
            .navigationTitle(formattedSummary)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("此刻") {
                        date = Date()
                        lastDayComponent = Calendar.current.dateComponents([.year, .month, .day], from: date)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确定") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var timeOnlyText: String {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        return df.string(from: date)
    }
}

// MARK: - Lightweight Transaction Editor Sheet (Opened on Tapping Any Record!)

struct TransactionEditorSheet: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let original: TransactionRecord

    @State private var kind: TransactionKind
    @State private var title: String
    @State private var amountText: String
    @State private var currency: CurrencyCode
    @State private var categoryID: String
    @State private var accountID: UUID?
    @State private var toAccountID: UUID?
    @State private var date: Date
    @State private var note: String

    @State private var showDateTimeSheet = false
    @State private var showAccountPicker = false
    @State private var showToAccountPicker = false
    @State private var showDeleteConfirm = false

    init(transaction: TransactionRecord) {
        self.original = transaction
        _kind = State(initialValue: transaction.kind)
        _title = State(initialValue: transaction.title)
        _amountText = State(initialValue: String(format: "%.2f", transaction.amount))
        _currency = State(initialValue: transaction.currency)
        _categoryID = State(initialValue: transaction.categoryID)
        _accountID = State(initialValue: transaction.accountID)
        _toAccountID = State(initialValue: transaction.toAccountID)
        _date = State(initialValue: transaction.date)
        _note = State(initialValue: transaction.note)
    }

    private var visibleCategories: [CategoryItem] {
        let target: TransactionKind = (kind == .income) ? .income : .expense
        return store.categories.filter { $0.kind == target }.sorted { $0.sortOrder < $1.sortOrder }
    }

    private var amountColor: Color {
        switch kind {
        case .income: return AppTheme.incomeGreen
        case .expense: return AppTheme.expenseCoral
        case .transfer: return AppTheme.budgetAccent
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("收支类型", selection: $kind) {
                        ForEach(TransactionKind.allCases) { k in
                            Text(k.rawValue).tag(k)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: kind) { _, newKind in
                        if newKind == .income {
                            if !visibleCategories.contains(where: { $0.id == categoryID }) {
                                categoryID = visibleCategories.first?.id ?? "salary"
                            }
                        } else if newKind == .expense {
                            if !visibleCategories.contains(where: { $0.id == categoryID }) {
                                categoryID = visibleCategories.first?.id ?? "food"
                            }
                        }
                    }

                    HStack {
                        Text(currency.symbol)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(amountColor)
                        TextField("金额", text: $amountText)
                            .font(.system(size: 28, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(amountColor)
                            .keyboardType(.decimalPad)
                    }
                    .padding(.vertical, 4)

                    TextField("标题 / 商户名", text: $title)
                        .font(.system(size: 16, weight: .medium))

                    Picker("币种", selection: $currency) {
                        ForEach(CurrencyCode.fiatCases) { code in
                            Text(code.shortPillTitle).tag(code)
                        }
                    }
                }

                if kind != .transfer {
                    Section("分类") {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 10) {
                            ForEach(visibleCategories) { cat in
                                let selected = cat.id == categoryID
                                Button {
                                    categoryID = cat.id
                                    store.hapticSelection()
                                } label: {
                                    VStack(spacing: 5) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(selected ? Color(hex: cat.colorHex) : AppTheme.elevatedSurface(colorScheme))
                                                .frame(width: 42, height: 42)
                                            Image(systemName: cat.sfSymbol)
                                                .font(.system(size: 16, weight: .semibold))
                                                .foregroundStyle(selected ? .white : Color(hex: cat.colorHex))
                                        }
                                        Text(cat.name)
                                            .font(.system(size: 11, weight: selected ? .bold : .regular))
                                            .foregroundStyle(selected ? AppTheme.primaryInk(colorScheme) : .secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }

                Section("账户与时间") {
                    Button { showAccountPicker = true } label: {
                        HStack {
                            Text(kind == .transfer ? "转出账户" : "付款/入账账户")
                                .foregroundStyle(.primary)
                            Spacer()
                            let acc = store.account(for: accountID)
                            Text(acc?.name ?? "未指定")
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    if kind == .transfer {
                        Button { showToAccountPicker = true } label: {
                            HStack {
                                Text("转入账户")
                                    .foregroundStyle(.primary)
                                Spacer()
                                let acc = store.account(for: toAccountID)
                                Text(acc?.name ?? "未指定")
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }

                    Button { showDateTimeSheet = true } label: {
                        HStack {
                            Text("记账时间")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text(store.formattedDateTime(date))
                                .foregroundStyle(AppTheme.budgetAccent)
                                .fontWeight(.medium)
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    TextField("备注（选填）", text: $note)
                }

                Section {
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        HStack {
                            Spacer()
                            Label("删除这笔账单", systemImage: "trash")
                                .font(.system(size: 15, weight: .semibold))
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle("编辑账单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { saveChanges() }
                        .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showDateTimeSheet) {
                ChineseDateTimePickerSheet(date: $date)
            }
            .sheet(isPresented: $showAccountPicker) {
                AccountQuickPickerSheet(title: kind == .transfer ? "转出账户" : "选择账户", selectedID: $accountID)
            }
            .sheet(isPresented: $showToAccountPicker) {
                AccountQuickPickerSheet(title: "转入账户", selectedID: $toAccountID)
            }
            .confirmationDialog("确定删除这笔账单吗？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("删除并回退账户余额", role: .destructive) {
                    store.deleteTransaction(original.id)
                    store.showToast("已删除账单「\(original.title)」")
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private func saveChanges() {
        let cleanedAmt = amountText.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let amt = Double(cleanedAmt), amt > 0 else {
            store.showToast("请输入大于 0 的有效金额", isWarning: true)
            return
        }
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var updated = original
        updated.kind = kind
        updated.amount = amt
        updated.currency = currency
        updated.categoryID = kind == .transfer ? "daily" : categoryID
        updated.accountID = accountID
        updated.toAccountID = kind == .transfer ? toAccountID : nil
        updated.date = date
        updated.title = cleanedTitle.isEmpty ? store.category(for: categoryID).name : cleanedTitle
        updated.note = note.trimmingCharacters(in: .whitespacesAndNewlines)

        store.updateTransaction(updated)
        dismiss()
    }
}
