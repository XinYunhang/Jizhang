import SwiftUI
import PhotosUI
import UIKit

struct AddTransactionSheet: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var preselectedAccountID: UUID? = nil
    var initialKind: TransactionKind = .expense

    @State private var kind: TransactionKind
    @State private var selectedCategoryID: String = "coffee"
    @State private var selectedAccountID: UUID?
    @State private var toAccountID: UUID?
    @State private var date: Date = Calendar.current.startOfDay(for: Date())
    @State private var note: String = ""
    @State private var selectedMerchant: (name: String, brandID: String)? = nil

    @State private var expression: String = ""
    @State private var showDatePicker: Bool = false
    @State private var showAccountPicker: Bool = false
    @State private var showToAccountPicker: Bool = false
    @State private var pickedPhotoItem: PhotosPickerItem? = nil
    @State private var isScanningReceipt: Bool = false

    @Namespace private var glassNS

    init(preselectedAccountID: UUID? = nil, initialKind: TransactionKind = .expense) {
        self.preselectedAccountID = preselectedAccountID
        self.initialKind = initialKind
        _kind = State(initialValue: initialKind)
        _selectedAccountID = State(initialValue: preselectedAccountID)
    }

    private var visibleCategories: [CategoryItem] {
        let target: TransactionKind = (kind == .income) ? .income : .expense
        return store.categories.filter { $0.kind == target }.sorted { $0.sortOrder < $1.sortOrder }
    }

    private var currentCategory: CategoryItem {
        store.category(for: selectedCategoryID)
    }

    private var headerColor: Color {
        if kind == .transfer { return Color(hex: "#3B62C9") }
        if kind == .income { return Color(hex: "#198754") }
        return Color(hex: currentCategory.colorHex)
    }

    private var evaluatedAmount: Double {
        evaluateSimpleMath(expression)
    }

    var body: some View {
        VStack(spacing: 0) {
            // 1. Dynamic Category-Colored Receipt Header with Sawtooth Tear Edge + AI Vision Scan Button
            VStack(spacing: 14) {
                GlassEffectContainer(spacing: 10) {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 42, height: 42)
                        }
                        .glassEffect(.regular.interactive(), in: Circle())

                        Spacer()

                        HStack(spacing: 4) {
                            ForEach(TransactionKind.allCases) { k in
                                Button {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                        kind = k
                                        if k == .income {
                                            selectedCategoryID = store.categories.first(where: { $0.kind == .income })?.id ?? "salary"
                                        } else if k == .expense {
                                            selectedCategoryID = store.categories.first(where: { $0.kind == .expense })?.id ?? "food"
                                        }
                                    }
                                    store.hapticSelection()
                                } label: {
                                    Text(k.rawValue)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(kind == k ? Color.black : Color.white.opacity(0.9))
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 9)
                                        .background {
                                            if kind == k {
                                                Capsule()
                                                    .fill(Color.white)
                                                    .matchedGeometryEffect(id: "kindPill", in: glassNS)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(4)
                        .glassEffect(.regular, in: Capsule())

                        Spacer()

                        // AI Vision Receipt Scan Photo Picker (Notion #5!)
                        PhotosPicker(selection: $pickedPhotoItem, matching: .images) {
                            Group {
                                if isScanningReceipt {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "camera.viewfinder")
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                            .frame(width: 42, height: 42)
                        }
                        .glassEffect(.regular.interactive(), in: Circle())
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)

                VStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.18))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(.white.opacity(0.82), lineWidth: 2)
                            )
                            .frame(width: 48, height: 48)
                        if let m = selectedMerchant {
                            BrandIconView(brandID: m.brandID, size: 42, cornerRadius: 11)
                        } else {
                            Image(systemName: kind == .transfer ? "arrow.left.arrow.right" : currentCategory.sfSymbol)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                    }

                    Text(kind == .transfer ? "账户互转" : (selectedMerchant?.name ?? currentCategory.name))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))

                    if expression.contains("+") || expression.contains("-") {
                        Text("\(store.settings.baseCurrency.symbol)\(expression)")
                            .font(.system(size: 32, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    } else {
                        SplitAmountText(
                            amount: evaluatedAmount,
                            integerSize: 42,
                            fractionSize: 24,
                            symbolSize: 26,
                            color: .white,
                            forceVisible: true
                        )
                    }
                }
                .padding(.bottom, 22)
            }
            .frame(maxWidth: .infinity)
            .background(
                SawtoothBottomShape(toothWidth: 16, toothHeight: 7)
                    .fill(headerColor)
                    .ignoresSafeArea(edges: .top)
            )
            .animation(.easeInOut(duration: 0.28), value: headerColor)

            // 2. Category Grid or Transfer Picker
            if kind == .transfer {
                transferSelectorPanel
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 14) {
                        ForEach(visibleCategories) { cat in
                            let isSelected = selectedCategoryID == cat.id
                            Button {
                                selectedCategoryID = cat.id
                                selectedMerchant = nil
                                store.hapticSelection()
                            } label: {
                                VStack(spacing: 6) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .fill(isSelected ? Color(hex: cat.colorHex) : AppTheme.cardSurface(colorScheme))
                                            .frame(width: 52, height: 52)
                                            .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
                                        Image(systemName: cat.sfSymbol)
                                            .font(.system(size: 20, weight: .semibold))
                                            .foregroundStyle(isSelected ? .white : Color(hex: cat.colorHex))
                                    }
                                    Text(cat.name)
                                        .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                                        .foregroundStyle(isSelected ? AppTheme.primaryInk(colorScheme) : AppTheme.secondaryInk(colorScheme))
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 10)
                }
            }

            Spacer(minLength: 4)

            // 3. Account / Date (Day Only — NO HH:mm per Notion #12!) / Note Pill Row
            HStack(spacing: 8) {
                Button { showAccountPicker = true } label: {
                    let acc = store.account(for: selectedAccountID ?? store.accounts.first?.id)
                    HStack(spacing: 6) {
                        BrandIconView(brandID: acc?.brandID, fallbackSymbol: "wallet.bifold.fill", fallbackHex: acc?.primaryHex ?? "#29A35B", size: 22, cornerRadius: 11)
                        Text(acc?.name ?? "无账户")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.primaryInk(colorScheme))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(Capsule().fill(AppTheme.cardSurface(colorScheme)))
                }
                .buttonStyle(.plain)

                Button { showDatePicker = true } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "calendar").font(.system(size: 13))
                        Text(store.formattedMonthDay(date))
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(Capsule().fill(AppTheme.cardSurface(colorScheme)))
                }
                .buttonStyle(.plain)

                TextField("备注", text: $note)
                    .font(.system(size: 13))
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(Capsule().fill(AppTheme.cardSurface(colorScheme)))
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)

            // 4. Calculator Keypad
            calculatorKeypad
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
        }
        .background(AppTheme.pageBackground(colorScheme))
        .onAppear {
            if selectedAccountID == nil {
                selectedAccountID = store.accounts.first(where: { $0.brandID == "wechat" })?.id ?? store.accounts.first?.id
            }
            if toAccountID == nil {
                toAccountID = store.accounts.first(where: { $0.id != selectedAccountID })?.id
            }
        }
        .onChange(of: pickedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                isScanningReceipt = true
                defer { isScanningReceipt = false; pickedPhotoItem = nil }
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    let parsed = await ReceiptScannerService.parseReceipt(image: img, snapshot: store.makeSnapshot())
                    if parsed.amount > 0 {
                        kind = parsed.kind
                        selectedCategoryID = parsed.categoryID
                        if let accID = parsed.accountID { selectedAccountID = accID }
                        date = Calendar.current.startOfDay(for: parsed.date)
                        expression = String(format: "%.2f", parsed.amount)
                        note = parsed.title
                        if let bid = parsed.brandID {
                            selectedMerchant = (parsed.merchantName ?? parsed.title, bid)
                        }
                        store.hapticSuccess()
                        store.showToast(parsed.usedAI ? "DeepSeek 已自动填单，点「完成」入账" : "本地识图已填单，点「完成」入账")
                    } else {
                        store.showToast("未识别到金额，请换张更清晰的截图", isWarning: true)
                    }
                }
            }
        }
        .sheet(isPresented: $showDatePicker) {
            NavigationStack {
                DatePicker("记账日期", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding()
                    .navigationTitle("选择日期")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("确定") { showDatePicker = false }
                        }
                    }
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showAccountPicker) {
            AccountQuickPickerSheet(title: kind == .transfer ? "转出账户" : "选择账户", selectedID: $selectedAccountID)
        }
        .sheet(isPresented: $showToAccountPicker) {
            AccountQuickPickerSheet(title: "转入账户", selectedID: $toAccountID)
        }
    }

    private var transferSelectorPanel: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Button { showAccountPicker = true } label: {
                    let from = store.account(for: selectedAccountID)
                    VStack(spacing: 8) {
                        Text("从").font(.caption).foregroundStyle(.secondary)
                        BrandIconView(brandID: from?.brandID, fallbackSymbol: "creditcard", fallbackHex: from?.primaryHex ?? "#666", size: 42, cornerRadius: 12)
                        Text(from?.name ?? "选择转出").font(.system(size: 14, weight: .bold)).foregroundStyle(AppTheme.primaryInk(colorScheme))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(RoundedRectangle(cornerRadius: 20).fill(AppTheme.cardSurface(colorScheme)))
                }
                .buttonStyle(.plain)

                Image(systemName: "arrow.right")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.secondary)

                Button { showToAccountPicker = true } label: {
                    let to = store.account(for: toAccountID)
                    VStack(spacing: 8) {
                        Text("到").font(.caption).foregroundStyle(.secondary)
                        BrandIconView(brandID: to?.brandID, fallbackSymbol: "creditcard", fallbackHex: to?.primaryHex ?? "#666", size: 42, cornerRadius: 12)
                        Text(to?.name ?? "选择转入").font(.system(size: 14, weight: .bold)).foregroundStyle(AppTheme.primaryInk(colorScheme))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(RoundedRectangle(cornerRadius: 20).fill(AppTheme.cardSurface(colorScheme)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.top, 24)
        }
    }

    private var calculatorKeypad: some View {
        VStack(spacing: 9) {
            HStack(spacing: 9) { keyButton("1"); keyButton("2"); keyButton("3"); backspaceKey }
            HStack(spacing: 9) { keyButton("4"); keyButton("5"); keyButton("6"); operatorKey("+") }
            HStack(spacing: 9) { keyButton("7"); keyButton("8"); keyButton("9"); operatorKey("-") }
            HStack(spacing: 9) {
                keyButton("."); keyButton("0")
                Button { saveTransaction(dismissAfter: false) } label: {
                    Text("再记")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(AppTheme.elevatedSurface(colorScheme)))
                }
                .buttonStyle(.plain)

                Button { saveTransaction(dismissAfter: true) } label: {
                    Text("完成")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(colorScheme == .dark ? .black : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(AppTheme.primaryInk(colorScheme)))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func keyButton(_ digit: String) -> some View {
        Button {
            store.hapticImpact(.light)
            appendDigit(digit)
        } label: {
            Text(digit)
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
        }
        .buttonStyle(.plain)
    }

    private func operatorKey(_ op: String) -> some View {
        Button {
            store.hapticImpact(.light)
            if !expression.isEmpty, let last = expression.last, last != "+", last != "-" {
                expression.append(op)
            }
        } label: {
            Text(op)
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(AppTheme.elevatedSurface(colorScheme)))
        }
        .buttonStyle(.plain)
    }

    private var backspaceKey: some View {
        Button {
            store.hapticImpact(.light)
            if !expression.isEmpty { expression.removeLast() }
        } label: {
            Image(systemName: "delete.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(AppTheme.elevatedSurface(colorScheme)))
        }
        .buttonStyle(.plain)
    }

    private func appendDigit(_ ch: String) {
        if ch == "." {
            let currentSeg = expression.split(whereSeparator: { $0 == "+" || $0 == "-" }).last.map(String.init) ?? ""
            if currentSeg.contains(".") { return }
            if currentSeg.isEmpty { expression.append("0") }
        }
        if expression.count < 18 { expression.append(ch) }
    }

    private func evaluateSimpleMath(_ expr: String) -> Double {
        let cleaned = expr.replacingOccurrences(of: " ", with: "")
        guard !cleaned.isEmpty else { return 0 }
        var total = 0.0
        var currentNum = ""
        var currentSign = 1.0
        for ch in cleaned {
            if ch == "+" || ch == "-" {
                if let val = Double(currentNum) { total += currentSign * val }
                currentNum = ""
                currentSign = (ch == "+") ? 1.0 : -1.0
            } else {
                currentNum.append(ch)
            }
        }
        if let val = Double(currentNum) { total += currentSign * val }
        return max(total, 0)
    }

    private func saveTransaction(dismissAfter: Bool) {
        let amt = evaluatedAmount
        guard amt > 0 else {
            store.showToast("请先输入金额", isWarning: true)
            return
        }
        let acc = store.account(for: selectedAccountID)
        let title: String
        if !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = note.trimmingCharacters(in: .whitespacesAndNewlines)
        } else if kind == .transfer {
            let toName = store.account(for: toAccountID)?.name ?? "账户"
            title = "转账至 \(toName)"
        } else {
            title = selectedMerchant?.name ?? currentCategory.name
        }

        // Preserve exact insertion order within chosen day while UI only ever displays month/day
        let now = Date()
        let cal = Calendar.current
        let finalDate = cal.isDateInToday(date) ? now : cal.startOfDay(for: date)

        let tx = TransactionRecord(
            kind: kind,
            amount: amt,
            currency: acc?.currency ?? store.settings.baseCurrency,
            date: finalDate,
            categoryID: kind == .transfer ? "daily" : selectedCategoryID,
            accountID: selectedAccountID,
            toAccountID: kind == .transfer ? toAccountID : nil,
            title: title,
            merchantName: selectedMerchant?.name,
            brandID: selectedMerchant?.brandID,
            note: note
        )
        store.addTransaction(tx)

        if dismissAfter {
            dismiss()
        } else {
            expression = ""
            note = ""
            store.showToast("已记一笔 \(store.formatAmount(amt, forceVisible: true))，继续记下一笔")
        }
    }
}

struct AccountQuickPickerSheet: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let title: String
    @Binding var selectedID: UUID?

    var body: some View {
        NavigationStack {
            List {
                if store.accounts.isEmpty {
                    Text("还没有账户，先去「钱包」页面添加账户吧")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.accounts) { acc in
                        Button {
                            selectedID = acc.id
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                BrandIconView(brandID: acc.brandID, fallbackSymbol: "creditcard", fallbackHex: acc.primaryHex, size: 34, cornerRadius: 10)
                                VStack(alignment: .leading) {
                                    Text(acc.name).font(.headline).foregroundStyle(.primary)
                                    Text(acc.subtitleDisplay).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(store.formatAmount(acc.balance, currency: acc.currency))
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                if selectedID == acc.id {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(AppTheme.budgetAccent)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } }
            }
        }
        .presentationDetents([.medium])
    }
}
