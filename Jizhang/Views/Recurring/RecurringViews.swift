import SwiftUI

// MARK: - 1. Recurring Bill Detail View (Brand Backdrop + Big Ticket + Actions + Stamped History)

struct BillDetailView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let billID: UUID
    @State private var showEditor: Bool = false

    private var bill: RecurringBill? {
        store.recurringBills.first { $0.id == billID }
    }

    var body: some View {
        if let bill {
            let accent = Color(hex: bill.accentHex)
            let daysLeft = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: bill.nextDueDate)).day ?? 0
            let nextM = Calendar.current.component(.month, from: bill.nextDueDate)
            let nextD = Calendar.current.component(.day, from: bill.nextDueDate)
            let baseAmt = store.toBase(bill.amount, currency: bill.currency)
            let monthlyAvg = baseAmt * bill.cycle.monthlyMultiplier
            let acc = store.account(for: bill.accountID)
            let cat = store.category(for: bill.categoryID)
            let totalPaidBase = bill.paidHistory.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }

            ZStack(alignment: .top) {
                LinearGradient(
                    colors: [accent.opacity(colorScheme == .dark ? 0.65 : 0.96), accent.opacity(colorScheme == .dark ? 0.30 : 0.68), AppTheme.pageBackground(colorScheme)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 18) {
                        // Top Glass Back + Edit
                        GlassEffectContainer(spacing: 12) {
                            HStack {
                                Button {
                                    dismiss()
                                } label: {
                                    Image(systemName: "arrow.left")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 44, height: 44)
                                }
                                .glassEffect(.regular.interactive(), in: Circle())

                                Spacer()

                                Button {
                                    showEditor = true
                                } label: {
                                    Image(systemName: "square.and.pencil")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 44, height: 44)
                                }
                                .glassEffect(.regular.interactive(), in: Circle())
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 12)

                        // Large White Receipt Ticket
                        VStack(spacing: 0) {
                            VStack(spacing: 10) {
                                BrandIconView(brandID: bill.brandID, fallbackSymbol: "repeat", fallbackHex: bill.accentHex, size: 78, cornerRadius: 20, showBorder: true)
                                    .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                                Text(bill.name)
                                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                Text(store.formattedShortDateWeekday(bill.nextDueDate))
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            }
                            .padding(.top, 26)
                            .padding(.bottom, 18)

                            DashedDividerLine(color: AppTheme.secondaryInk(colorScheme).opacity(0.28))
                                .padding(.horizontal, 22)

                            VStack(spacing: 4) {
                                SplitAmountText(
                                    amount: baseAmt,
                                    integerSize: 34,
                                    fractionSize: 20,
                                    symbolSize: 22,
                                    color: AppTheme.primaryInk(colorScheme)
                                )
                                if bill.currency != store.settings.baseCurrency {
                                    Text(store.formatAmount(bill.amount, currency: bill.currency))
                                        .font(.system(size: 14, weight: .medium, design: .rounded))
                                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                                }
                            }
                            .padding(.vertical, 22)
                        }
                        .frame(width: 248)
                        .background(
                            TicketStubShape(cornerRadius: 28, notchRadius: 11, notchYRatio: 0.61)
                                .fill(AppTheme.ticketSurface(colorScheme))
                                .shadow(color: .black.opacity(0.14), radius: 18, y: 10)
                        )

                        // Next Billing Pill Banner
                        Text(bill.status == .active
                             ? "下次扣款 \(nextM)月\(nextD)日 · \(daysLeft <= 0 ? "今天" : "\(daysLeft) 天后")"
                             : "当前状态：\(bill.status.rawValue)")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.primaryInk(colorScheme))
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(AppTheme.ticketSurface(colorScheme).opacity(0.92)))

                        // 3 Quick Actions: Mark Paid / Pause / Cancel
                        HStack(spacing: 12) {
                            actionTile(icon: "checkmark.seal", title: "标记已扣", color: AppTheme.primaryInk(colorScheme)) {
                                store.markRecurringBillPaid(bill.id)
                            }
                            actionTile(
                                icon: bill.status == .paused ? "play.fill" : "pause",
                                title: bill.status == .paused ? "恢复" : "暂停",
                                color: AppTheme.primaryInk(colorScheme)
                            ) {
                                store.togglePauseRecurringBill(bill.id)
                            }
                            actionTile(icon: "xmark.circle", title: "取消账单", color: AppTheme.warningOrange) {
                                store.cancelRecurringBill(bill.id)
                            }
                        }
                        .padding(.horizontal, 20)

                        // Metadata Table Card
                        VStack(spacing: 0) {
                            metaRow("金额", bill.currency == store.settings.baseCurrency
                                    ? store.formatAmount(baseAmt)
                                    : "\(store.formatAmount(bill.amount, currency: bill.currency)) ≈ \(store.formatAmount(baseAmt))")
                            Divider().padding(.leading, 18)
                            metaRow("周期", bill.cycle.rawValue)
                            Divider().padding(.leading, 18)
                            metaRow("月均", store.formatAmount(monthlyAvg))
                            Divider().padding(.leading, 18)
                            HStack {
                                Text("支付方式").font(.system(size: 14)).foregroundStyle(AppTheme.secondaryInk(colorScheme))
                                Spacer()
                                if let acc {
                                    HStack(spacing: 6) {
                                        BrandIconView(brandID: acc.brandID, fallbackSymbol: "creditcard", fallbackHex: acc.primaryHex, size: 20, cornerRadius: 10)
                                        Text(acc.name).font(.system(size: 14, weight: .semibold))
                                    }
                                } else {
                                    Text("未绑定").font(.system(size: 14)).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 18).padding(.vertical, 14)
                            Divider().padding(.leading, 18)
                            metaRow("分类", cat.name)
                            Divider().padding(.leading, 18)
                            metaRow("开始于", formattedYMD(bill.startDate))
                            Divider().padding(.leading, 18)
                            metaRow("累计已付", "\(store.formatAmount(totalPaidBase)) · \(bill.paidHistory.count) 次")
                            Divider().padding(.leading, 18)
                            metaRow("自动记账", bill.autoRecord ? "到期自动记一笔" : "仅提醒，手动记账")
                            Divider().padding(.leading, 18)
                            metaRow("提醒", "提前 \(bill.remindDaysBefore) 天 \(store.settings.reminderTimeString)")
                        }
                        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
                        .padding(.horizontal, 20)

                        // Paid History Horizontal Chips with Red Rubber Stamp
                        if !bill.paidHistory.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("扣款记录")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                    .padding(.horizontal, 22)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 12) {
                                        ForEach(bill.paidHistory.reversed()) { log in
                                            let lm = Calendar.current.component(.month, from: log.date)
                                            let ld = Calendar.current.component(.day, from: log.date)
                                            ZStack(alignment: .bottomTrailing) {
                                                VStack(alignment: .leading, spacing: 6) {
                                                    Text("\(lm)月\(ld)日")
                                                        .font(.system(size: 14, weight: .bold))
                                                    Text(log.statusLabel)
                                                        .font(.system(size: 11))
                                                        .foregroundStyle(.secondary)
                                                    Spacer()
                                                    Text(store.formatAmount(log.amount, currency: log.currency))
                                                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                                                        .monospacedDigit()
                                                    if log.currency != store.settings.baseCurrency {
                                                        Text(store.formatAmount(store.toBase(log.amount, currency: log.currency)))
                                                            .font(.system(size: 11))
                                                            .foregroundStyle(.secondary)
                                                    }
                                                }
                                                .padding(14)
                                                .frame(width: 118, height: 116, alignment: .leading)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                        .fill(AppTheme.cardSurface(colorScheme))
                                                )

                                                PaidRubberStampView(date: log.date, size: 46)
                                                    .offset(x: -4, y: -4)
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 20)
                                }
                            }
                        }
                    }
                    .padding(.bottom, 40)
                }
            }
            .sheet(isPresented: $showEditor) {
                BillEditorView(existingBill: bill)
            }
        } else {
            Text("账单已删除").onAppear { dismiss() }
        }
    }

    private func actionTile(icon: String, title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .frame(height: 68)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(AppTheme.cardSurface(colorScheme))
            )
        }
        .buttonStyle(.plain)
    }

    private func metaRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14))
                .foregroundStyle(AppTheme.secondaryInk(colorScheme))
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private func formattedYMD(_ d: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy年M月d日"
        return df.string(from: d)
    }
}

// MARK: - 2. Recurring Bills Management List

struct RecurringListView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var showCatalog: Bool = false
    @State private var selectedBill: RecurringBill? = nil

    var body: some View {
        let monthly = store.monthlyFixedRecurringTotal
        let active = store.activeRecurringBills
        let inactive = store.recurringBills.filter { $0.status != .active }

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Monthly Fixed Summary
                VStack(alignment: .leading, spacing: 6) {
                    Text("每月固定支出")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    SplitAmountText(
                        amount: monthly,
                        integerSize: 34,
                        fractionSize: 20,
                        symbolSize: 22,
                        color: AppTheme.primaryInk(colorScheme)
                    )
                    Text("\(active.count) 个在扣 · 一年约 \(store.formatAmount(monthly * 12))")
                        .font(.system(size: 13))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }
                .padding(.horizontal, 4)

                // Global Auto-Record Toggle Card
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("到期自动记一笔")
                            .font(.system(size: 15, weight: .bold))
                        Text("每一期到了扣款日，自动记成一笔支出（从开始记账那天算起）")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.settings.autoRecordRecurring },
                        set: { store.settings.autoRecordRecurring = $0; store.save() }
                    ))
                    .labelsHidden()
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))

                // Active list
                HStack {
                    Text("在扣").font(.system(size: 14, weight: .bold))
                    Spacer()
                    Text("\(active.count) 个").font(.system(size: 13)).foregroundStyle(.secondary)
                }

                VStack(spacing: 0) {
                    ForEach(Array(active.enumerated()), id: \.element.id) { idx, bill in
                        Button {
                            selectedBill = bill
                        } label: {
                            billListRow(bill)
                        }
                        .buttonStyle(.plain)
                        if idx < active.count - 1 {
                            Divider().padding(.leading, 68)
                        }
                    }
                }
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))

                if !inactive.isEmpty {
                    Text("已暂停 / 已取消")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.secondary)
                    VStack(spacing: 0) {
                        ForEach(Array(inactive.enumerated()), id: \.element.id) { idx, bill in
                            Button { selectedBill = bill } label: { billListRow(bill) }
                                .buttonStyle(.plain)
                                .opacity(0.62)
                            if idx < inactive.count - 1 {
                                Divider().padding(.leading, 68)
                            }
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
                }
            }
            .padding(18)
        }
        .background(AppTheme.pageBackground(colorScheme))
        .navigationTitle("周期账单")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("关闭") { dismiss() }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showCatalog = true
                } label: {
                    Image(systemName: "plus")
                        .fontWeight(.bold)
                }
            }
        }
        .sheet(isPresented: $showCatalog) {
            NavigationStack {
                BrandCatalogView()
            }
        }
        .sheet(item: $selectedBill) { bill in
            BillDetailView(billID: bill.id)
        }
    }

    private func billListRow(_ bill: RecurringBill) -> some View {
        let m = Calendar.current.component(.month, from: bill.nextDueDate)
        let d = Calendar.current.component(.day, from: bill.nextDueDate)
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: bill.nextDueDate)).day ?? 0
        let acc = store.account(for: bill.accountID)

        return HStack(spacing: 12) {
            BrandIconView(brandID: bill.brandID, fallbackSymbol: "repeat", fallbackHex: bill.accentHex, size: 42, cornerRadius: 12)
            VStack(alignment: .leading, spacing: 3) {
                Text(bill.name).font(.system(size: 15, weight: .bold)).foregroundStyle(AppTheme.primaryInk(colorScheme))
                Text("\(bill.cycle.rawValue) · 下次 \(m)月\(d)日 (\(max(days, 0))天后)")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(store.formatAmount(bill.amount, currency: bill.currency))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                if let acc {
                    Text(acc.name)
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
    }
}

// MARK: - 3. Brand Catalog View (Real Web Icons across 9 Sections)

struct BrandCatalogView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var searchText: String = ""
    @State private var selectedCatalogItem: BrandCatalogItem? = nil
    @State private var showCustomEditor: Bool = false

    private var filteredBrands: [BrandCatalogItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return BrandCatalog.allSubscriptionBrands }
        return BrandCatalog.allSubscriptionBrands.filter {
            $0.name.lowercased().contains(q) || $0.section.rawValue.lowercased().contains(q) || $0.id.contains(q)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("添加周期账单")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                    Text("选一个服务，常见套餐会自动填好")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }

                // Search bar
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("搜索 Claude、网盘、音乐...", text: $searchText)
                        .font(.system(size: 15))
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(Capsule().fill(AppTheme.cardSurface(colorScheme)))

                // Custom Bill Card
                Button {
                    showCustomEditor = true
                } label: {
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AppTheme.elevatedSurface(colorScheme))
                            .frame(width: 48, height: 48)
                            .overlay {
                                Image(systemName: "plus")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                            }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("自定义账单（房租、保险...）")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                            Text("目录里没有的服务，自己填名字和金额")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
                }
                .buttonStyle(.plain)

                // Categorized Brand Grids
                ForEach(BrandSection.allCases) { section in
                    let items = filteredBrands.filter { $0.section == section }
                    if !items.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(section.rawValue)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(AppTheme.secondaryInk(colorScheme))

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 16) {
                                ForEach(items) { brand in
                                    Button {
                                        selectedCatalogItem = brand
                                    } label: {
                                        VStack(spacing: 7) {
                                            BrandIconView(brandID: brand.id, fallbackHex: brand.accentHex, size: 58, cornerRadius: 15)
                                                .shadow(color: .black.opacity(0.08), radius: 5, y: 3)
                                            Text(brand.name)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                                .lineLimit(1)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(AppTheme.pageBackground(colorScheme))
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
        }
        .sheet(item: $selectedCatalogItem) { brand in
            BillEditorView(catalogBrand: brand) {
                dismiss()
            }
        }
        .sheet(isPresented: $showCustomEditor) {
            BillEditorView(catalogBrand: nil) {
                dismiss()
            }
        }
    }
}

// MARK: - 4. Bill Editor View (Brand Header + Glass Amount Box + Preset Plans + Fiat & Crypto Currencies)

struct BillEditorView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var existingBill: RecurringBill? = nil
    var catalogBrand: BrandCatalogItem? = nil
    var onSavedDismissParent: (() -> Void)? = nil

    @State private var name: String = ""
    @State private var subtitle: String = ""
    @State private var amount: Double = 0
    @State private var amountInputText: String = ""
    @State private var currency: CurrencyCode = .usd
    @State private var cycle: BillingCycle = .monthly
    @State private var nextDueDate: Date = Date()
    @State private var accountID: UUID? = nil
    @State private var categoryID: String = "sub"
    @State private var autoRecord: Bool = true
    @State private var remindDaysBefore: Int = 1
    @State private var accentHex: String = "#C76342"
    @State private var brandID: String? = nil
    @State private var showAmountEditor: Bool = false

    private var matchingPresets: [BrandPlanPreset] {
        BrandCatalog.item(for: brandID)?.plans ?? []
    }

    var body: some View {
        let accent = Color(hex: accentHex)
        let baseConverted = store.toBase(amount, currency: currency)

        ZStack(alignment: .top) {
            accent.opacity(colorScheme == .dark ? 0.55 : 0.94).ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "arrow.left")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                    }
                    .glassEffect(.regular.interactive(), in: Circle())

                    Text(existingBill == nil ? "新增周期账单" : "编辑周期账单")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.leading, 6)

                    Spacer()

                    Button {
                        saveBill()
                    } label: {
                        Text("保存")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(height: 38)
                    }
                    .glassEffect(.regular.interactive(), in: Capsule())
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)

                // Brand Icon + Editable Name + Glass Amount Box
                VStack(spacing: 10) {
                    BrandIconView(brandID: brandID, fallbackSymbol: "repeat", fallbackHex: accentHex, size: 68, cornerRadius: 18, showBorder: true)
                    TextField("账单名称", text: $name)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    TextField("账号 / 备注名（可不填）", text: $subtitle)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.8))

                    // Liquid Glass Tappable Amount Box
                    Button {
                        amountInputText = amount > 0 ? String(format: "%.2f", amount) : ""
                        showAmountEditor = true
                    } label: {
                        VStack(spacing: 4) {
                            SplitAmountText(
                                amount: amount,
                                currency: currency,
                                integerSize: 32,
                                fractionSize: 19,
                                symbolSize: 22,
                                color: .white,
                                forceVisible: true
                            )
                            Text("≈ \(store.formatAmount(baseConverted, forceVisible: true)) · 点按修改")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.82))
                        }
                        .padding(.horizontal, 28)
                        .padding(.vertical, 14)
                    }
                    .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .padding(.top, 4)
                }
                .padding(.vertical, 16)

                // White Bottom Form Sheet
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        // Common Plans ("常见套餐")
                        if !matchingPresets.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("常见套餐")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.secondary)
                                ForEach(matchingPresets) { preset in
                                    let isMatch = (name == preset.label && abs(amount - preset.amount) < 0.01 && currency == preset.currency)
                                    Button {
                                        name = preset.label
                                        amount = preset.amount
                                        currency = preset.currency
                                        cycle = preset.cycle
                                        store.hapticSelection()
                                    } label: {
                                        Text(preset.displayPill)
                                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                                            .foregroundStyle(isMatch ? .white : AppTheme.primaryInk(colorScheme))
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 11)
                                            .background(Capsule().fill(isMatch ? accent : AppTheme.elevatedSurface(colorScheme)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        // Fiat Currencies
                        VStack(alignment: .leading, spacing: 10) {
                            Text("币种").font(.system(size: 13, weight: .bold)).foregroundStyle(.secondary)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 98), spacing: 8)], alignment: .leading, spacing: 8) {
                                ForEach(CurrencyCode.fiatCases) { c in
                                    currencyPill(c, accent: accent)
                                }
                            }
                            Text("虚拟币").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary).padding(.top, 4)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 8)], alignment: .leading, spacing: 8) {
                                ForEach(CurrencyCode.cryptoCases) { c in
                                    currencyPill(c, accent: accent)
                                }
                            }
                        }

                        // Cycle + Due Date + Account + Remind
                        VStack(spacing: 12) {
                            Picker("扣款周期", selection: $cycle) {
                                ForEach(BillingCycle.allCases) { cy in
                                    Text(cy.rawValue).tag(cy)
                                }
                            }
                            .pickerStyle(.segmented)

                            DatePicker("下次扣款日", selection: $nextDueDate, displayedComponents: .date)
                                .padding(.vertical, 4)

                            HStack {
                                Text("支付账户").font(.system(size: 15))
                                Spacer()
                                Picker("支付账户", selection: $accountID) {
                                    Text("未绑定").tag(UUID?.none)
                                    ForEach(store.accounts) { acc in
                                        Text(acc.name).tag(UUID?.some(acc.id))
                                    }
                                }
                                .tint(accent)
                            }

                            Stepper("提前提醒：\(remindDaysBefore) 天", value: $remindDaysBefore, in: 0...14)

                            Toggle("到期自动记一笔", isOn: $autoRecord)
                                .tint(accent)
                        }
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 20).fill(AppTheme.elevatedSurface(colorScheme)))

                        if let existingBill {
                            Button(role: .destructive) {
                                store.deleteRecurringBill(existingBill.id)
                                dismiss()
                            } label: {
                                Text("永久删除该周期账单")
                                    .font(.system(size: 15, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.red.opacity(0.12)))
                            }
                        }
                    }
                    .padding(20)
                }
                .background(
                    UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
                        .fill(AppTheme.cardSurface(colorScheme))
                        .ignoresSafeArea(edges: .bottom)
                )
            }
        }
        .onAppear {
            if let b = existingBill {
                name = b.name
                subtitle = b.subtitle
                amount = b.amount
                currency = b.currency
                cycle = b.cycle
                nextDueDate = b.nextDueDate
                accountID = b.accountID
                categoryID = b.categoryID
                autoRecord = b.autoRecord
                remindDaysBefore = b.remindDaysBefore
                accentHex = b.accentHex
                brandID = b.brandID
            } else if let brand = catalogBrand {
                brandID = brand.id
                accentHex = brand.accentHex
                categoryID = brand.defaultCategoryID
                if let firstPlan = brand.plans.first {
                    name = firstPlan.label
                    amount = firstPlan.amount
                    currency = firstPlan.currency
                    cycle = firstPlan.cycle
                } else {
                    name = brand.name
                    amount = 20
                    currency = .cny
                }
                accountID = store.accounts.first?.id
                remindDaysBefore = store.settings.defaultRemindDaysBefore
                nextDueDate = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
            } else {
                name = ""
                amount = 100
                currency = store.settings.baseCurrency
                accountID = store.accounts.first?.id
                remindDaysBefore = store.settings.defaultRemindDaysBefore
            }
        }
        .sheet(isPresented: $showAmountEditor) {
            NavigationStack {
                VStack(spacing: 16) {
                    Text("\(currency.symbol)\(amountInputText.isEmpty ? "0" : amountInputText)")
                        .font(.system(size: 36, weight: .heavy, design: .rounded))
                        .padding(.top, 16)
                    TextField("输入金额", text: $amountInputText)
                        .keyboardType(.decimalPad)
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                        .padding()
                        .background(RoundedRectangle(cornerRadius: 16).fill(AppTheme.elevatedSurface(colorScheme)))
                        .padding(.horizontal)
                    Spacer()
                }
                .navigationTitle("修改金额")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("确定") {
                            if let val = Double(amountInputText), val >= 0 {
                                amount = val
                            }
                            showAmountEditor = false
                        }
                    }
                }
            }
            .presentationDetents([.fraction(0.32)])
        }
    }

    private func currencyPill(_ c: CurrencyCode, accent: Color) -> some View {
        Button {
            currency = c
            store.hapticSelection()
        } label: {
            Text(c.shortPillTitle)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(currency == c ? .white : AppTheme.primaryInk(colorScheme))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity)
                .background(Capsule().fill(currency == c ? accent : AppTheme.elevatedSurface(colorScheme)))
        }
        .buttonStyle(.plain)
    }

    private func saveBill() {
        let finalName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let bill = RecurringBill(
            id: existingBill?.id ?? UUID(),
            name: finalName.isEmpty ? "周期账单" : finalName,
            subtitle: subtitle,
            brandID: brandID,
            amount: max(amount, 0.01),
            currency: currency,
            cycle: cycle,
            startDate: existingBill?.startDate ?? Date(),
            nextDueDate: nextDueDate,
            accountID: accountID,
            categoryID: categoryID,
            status: existingBill?.status ?? .active,
            autoRecord: autoRecord,
            remindDaysBefore: remindDaysBefore,
            accentHex: accentHex,
            paidHistory: existingBill?.paidHistory ?? []
        )
        store.saveRecurringBill(bill)
        store.hapticSuccess()
        dismiss()
        onSavedDismissParent?()
    }
}
