import SwiftUI

struct OverviewTabView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    @Binding var selectedTab: RootTab
    var onOpenAdd: () -> Void
    var onOpenAssistant: () -> Void

    @State private var selectedDeckIndex: Int = 0
    @State private var selectedBillForDetail: RecurringBill? = nil
    @State private var showRecurringList: Bool = false
    @State private var editingQuickLog: QuickLogTemplate? = nil
    @State private var quickLogWarningBanner: String? = nil
    @State private var showQuickLogManager: Bool = false

    private var deckItems: [TicketDeckItem] {
        store.ticketDeckItems()
    }

    private var activeDeckItem: TicketDeckItem? {
        guard !deckItems.isEmpty else { return nil }
        let safeIdx = min(max(selectedDeckIndex, 0), deckItems.count - 1)
        return deckItems[safeIdx]
    }

    private var heroAccentColor: Color {
        Color(hex: activeDeckItem?.accentHex ?? "#B8734B")
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Dynamic Brand Ambient Backdrop
            ambientBackdrop
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    // 1. Top Header + 3D Ticket Deck + Tactile Ruler Scrubber
                    heroSection

                    // 2. Rounded Overlapping Dashboard Sheet
                    dashboardSheet
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .sheet(item: $selectedBillForDetail) { bill in
            BillDetailView(billID: bill.id)
        }
        .sheet(isPresented: $showRecurringList) {
            NavigationStack {
                RecurringListView()
            }
        }
        .sheet(item: $editingQuickLog) { tpl in
            QuickLogEditorSheet(
                template: tpl,
                warningBanner: quickLogWarningBanner
            ) { updated in
                store.saveQuickLog(updated)
                editingQuickLog = nil
                quickLogWarningBanner = nil
            } onDelete: {
                store.deleteQuickLog(tpl.id)
                editingQuickLog = nil
                quickLogWarningBanner = nil
            }
        }
        .sheet(isPresented: $showQuickLogManager) {
            QuickLogManagerSheet()
        }
        .onChange(of: deckItems.count) { _, newCount in
            if selectedDeckIndex >= newCount {
                selectedDeckIndex = max(0, newCount - 1)
            }
        }
    }

    // MARK: - Ambient Backdrop

    private var ambientBackdrop: some View {
        ZStack {
            AppTheme.pageBackground(colorScheme)
            LinearGradient(
                stops: [
                    .init(color: heroAccentColor.opacity(colorScheme == .dark ? 0.55 : 0.94), location: 0.0),
                    .init(color: heroAccentColor.opacity(colorScheme == .dark ? 0.25 : 0.72), location: 0.42),
                    .init(color: AppTheme.pageBackground(colorScheme), location: 0.68),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .animation(.easeInOut(duration: 0.42), value: activeDeckItem?.accentHex)
        }
    }

    // MARK: - Hero Section (Header + Deck + Ruler)

    private var heroSection: some View {
        VStack(spacing: 14) {
            // Top bar
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.relativeDayHeadline(offset: activeDeckItem?.dayOffsetFromToday ?? 0))
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.25), value: selectedDeckIndex)

                    if let d = activeDeckItem?.date {
                        Text("\(store.weekdayChinese(d)) · \(Calendar.current.component(.month, from: d))月\(Calendar.current.component(.day, from: d))日")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.84))
                    }
                }

                Spacer()

                // iOS 26 Liquid Glass Action Pair
                GlassEffectContainer(spacing: 10) {
                    HStack(spacing: 10) {
                        Button {
                            store.hapticImpact(.light)
                            onOpenAssistant()
                        } label: {
                            Image(systemName: "sparkles")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                        }
                        .glassEffect(.regular.interactive(), in: Circle())

                        Button {
                            store.hapticImpact(.light)
                            onOpenAdd()
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                        }
                        .glassEffect(.regular.interactive(), in: Circle())
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)

            // 3D Fanned Ticket Deck
            ReceiptDeckView(
                items: deckItems,
                selectedIndex: $selectedDeckIndex
            ) { tapped in
                if tapped.isEmptyTodayPlaceholder {
                    onOpenAdd()
                } else if let billID = tapped.recurringBillID,
                          let bill = store.recurringBills.first(where: { $0.id == billID }) {
                    selectedBillForDetail = bill
                } else {
                    selectedTab = .calendar
                }
            }
            .frame(height: 232)

            // Tactile Ruler Scrubber
            DateRulerScrubber(
                items: deckItems,
                selectedIndex: $selectedDeckIndex
            )
            .frame(height: 54)
            .padding(.bottom, 10)
        }
    }

    // MARK: - Overlapping Dashboard Sheet

    private var dashboardSheet: some View {
        let now = Date()
        let monthNum = Calendar.current.component(.month, from: now)
        let spent = store.monthlyExpense(for: now)
        let income = store.monthlyIncome(for: now)
        let txCount = store.monthlyTransactionCount(for: now)
        let budget = store.budgetMetrics(for: now)
        let weekly = store.weeklyBarPoints()
        let shortfall = store.allAccountShortfalls()
        let remBills = store.remainingRecurringTotal(inMonthOf: now)

        return VStack(alignment: .leading, spacing: 18) {
            // Grabber Pill
            HStack {
                Spacer()
                Capsule()
                    .fill(Color.secondary.opacity(0.28))
                    .frame(width: 38, height: 4.5)
                Spacer()
            }
            .padding(.top, 10)

            // Monthly Summary Header
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Button {
                        store.togglePrivacyMask()
                    } label: {
                        HStack(spacing: 6) {
                            Text("\(monthNum)月支出")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            Image(systemName: store.settings.hideAllAmounts ? "eye.slash" : "eye")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        }
                    }
                    .buttonStyle(.plain)

                    SplitAmountText(
                        amount: spent,
                        integerSize: 34,
                        fractionSize: 20,
                        symbolSize: 22,
                        color: AppTheme.primaryInk(colorScheme)
                    )
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 4) {
                        Text("收入")
                            .font(.system(size: 13))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        Text(store.formatAmount(income, signed: true))
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.incomeGreen)
                    }
                    Text("\(txCount) 笔")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }
            }

            // Budget Ticket Bar
            BudgetTicketBarView(
                spent: budget.spent,
                remaining: budget.remaining,
                ratio: budget.ratio,
                dailyAllowance: budget.dailyAllowance
            )

            // Quick Log Strip ("随手记")
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("随手记 · 点一下就记一笔")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    Spacer()
                    Button {
                        showQuickLogManager = true
                    } label: {
                        HStack(spacing: 2) {
                            Text("编辑")
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                    .buttonStyle(.plain)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(store.quickLogs) { tpl in
                            quickLogChip(tpl)
                        }
                        Button {
                            quickLogWarningBanner = nil
                            editingQuickLog = QuickLogTemplate(
                                name: "",
                                amount: 10,
                                categoryID: "coffee",
                                accountID: store.accounts.first?.id
                            )
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "plus")
                                    .font(.system(size: 14, weight: .semibold))
                                Text("添加")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            .padding(.horizontal, 16)
                            .frame(height: 58)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(AppTheme.cardSurface(colorScheme))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Featured Peelable Account Preview Cards (2-up)
            if !store.accounts.isEmpty {
                let previewAccounts = featuredAccounts(shortfalls: shortfall.shortAccounts)
                HStack(spacing: 12) {
                    ForEach(previewAccounts) { acc in
                        OverviewMiniAccountCard(
                            account: acc,
                            shortfallInfo: store.forecast(for: acc)
                        ) {
                            selectedTab = .wallet
                        }
                    }
                }
            }

            // Bento Row: Weekly Bar Chart + Bill Shortfall Card
            HStack(spacing: 12) {
                WeeklyMiniChartCard(points: weekly.points, totalSpent: weekly.totalSpent)
                BillShortfallBentoCard(
                    shortCount: shortfall.shortAccounts.count,
                    totalGap: shortfall.totalGapBase,
                    accountCount: store.accounts.count
                ) {
                    selectedTab = .wallet
                }
            }

            // Recent Transactions
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("最近记账")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    Spacer()
                    Button {
                        selectedTab = .calendar
                    } label: {
                        HStack(spacing: 2) {
                            Text("去日历看全部")
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .font(.system(size: 13))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                    .buttonStyle(.plain)
                }

                if store.transactions.isEmpty {
                    emptySectionCard(title: "还没有流水记录", subtitle: "点右上角 + 号记下你的第一笔账单")
                } else {
                    VStack(spacing: 0) {
                        let recent = Array(store.transactions.prefix(5))
                        ForEach(Array(recent.enumerated()), id: \.element.id) { idx, tx in
                            recentTransactionRow(tx)
                            if idx < recent.count - 1 {
                                Divider().padding(.leading, 62)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(AppTheme.cardSurface(colorScheme))
                    )
                }
            }

            // Upcoming Recurring Bills
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("待扣账单")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    Spacer()
                    Button {
                        showRecurringList = true
                    } label: {
                        HStack(spacing: 2) {
                            Text("\(store.activeRecurringBills.count) 个周期账单")
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .font(.system(size: 13))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                    .buttonStyle(.plain)
                }

                if store.activeRecurringBills.isEmpty {
                    Button {
                        showRecurringList = true
                    } label: {
                        emptySectionCard(title: "添加周期订阅账单", subtitle: "自动追踪 Claude、iCloud+、房租与话费扣款日")
                    }
                    .buttonStyle(.plain)
                } else {
                    VStack(spacing: 10) {
                        ForEach(store.activeRecurringBills.prefix(5)) { bill in
                            Button {
                                selectedBillForDetail = bill
                            } label: {
                                upcomingBillRow(bill)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Bottom Insight Pill
            Button {
                selectedTab = .report
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.budgetAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("本月预算还剩 \(store.formatAmount(budget.remaining))")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.primaryInk(colorScheme))
                        Text("月底前还有 \(remBills.count) 笔周期账单待扣，点击查看完整报告")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(AppTheme.cardSurface(colorScheme))
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 120)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: 32,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 32,
                style: .continuous
            )
            .fill(AppTheme.pageBackground(colorScheme))
        )
    }

    // MARK: - Subcomponents

    private func featuredAccounts(shortfalls: [AccountShortfallInfo]) -> [Account] {
        var picked: [Account] = []
        for s in shortfalls.prefix(2) {
            picked.append(s.account)
        }
        for acc in store.accounts where !picked.contains(where: { $0.id == acc.id }) && picked.count < 2 {
            picked.append(acc)
        }
        return picked
    }

    private func quickLogChip(_ tpl: QuickLogTemplate) -> some View {
        let cat = store.category(for: tpl.categoryID)
        let acc = store.account(for: tpl.accountID)
        return Button {
            if !store.triggerQuickLog(tpl) {
                quickLogWarningBanner = "「\(tpl.name)」用的账户删掉了，换一个付款账户"
                editingQuickLog = tpl
            }
        } label: {
            HStack(spacing: 10) {
                BrandIconView(
                    brandID: tpl.brandID,
                    fallbackSymbol: cat.sfSymbol,
                    fallbackHex: cat.colorHex,
                    size: 36,
                    cornerRadius: 11
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(tpl.name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    HStack(spacing: 4) {
                        Text(store.formatAmount(tpl.amount, forceVisible: true))
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        Text("·")
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        if let acc {
                            Text(acc.name)
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        } else {
                            Text("账户已删")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AppTheme.warningOrange)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(AppTheme.cardSurface(colorScheme))
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("编辑随手记") {
                quickLogWarningBanner = nil
                editingQuickLog = tpl
            }
            Button("删除", role: .destructive) {
                store.deleteQuickLog(tpl.id)
            }
        }
    }

    private func recentTransactionRow(_ tx: TransactionRecord) -> some View {
        let cat = store.category(for: tx.categoryID)
        let df = DateFormatter()
        df.dateFormat = Calendar.current.isDateInToday(tx.date) ? "'今天' HH:mm" : "M月d日 HH:mm"

        return HStack(spacing: 12) {
            BrandIconView(
                brandID: tx.brandID,
                fallbackSymbol: cat.sfSymbol,
                fallbackHex: cat.colorHex,
                size: 40,
                cornerRadius: 12
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(tx.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    .lineLimit(1)
                Text("\(df.string(from: tx.date))\(tx.note.isEmpty ? "" : " · \(tx.note)")")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                let signedAmt = tx.kind == .income ? tx.amount : -tx.amount
                Text(store.formatAmount(signedAmt, currency: tx.currency, signed: true))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tx.kind == .income ? AppTheme.incomeGreen : AppTheme.primaryInk(colorScheme))
                Text(cat.name)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func upcomingBillRow(_ bill: RecurringBill) -> some View {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: bill.nextDueDate)).day ?? 0
        let acc = store.account(for: bill.accountID)
        let m = Calendar.current.component(.month, from: bill.nextDueDate)
        let d = Calendar.current.component(.day, from: bill.nextDueDate)

        return HStack(spacing: 12) {
            BrandIconView(brandID: bill.brandID, fallbackSymbol: "repeat", fallbackHex: bill.accentHex, size: 42, cornerRadius: 12)

            VStack(alignment: .leading, spacing: 4) {
                Text(bill.name)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text("\(m)月\(d)日 · \(days == 0 ? "今天" : "\(days)天后")")
                        .font(.system(size: 12))
                        .foregroundStyle(days <= 3 ? AppTheme.warningOrange : AppTheme.secondaryInk(colorScheme))
                    if let acc {
                        Text(acc.name)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(AppTheme.elevatedSurface(colorScheme)))
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(store.formatAmount(store.toBase(bill.amount, currency: bill.currency)))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                if bill.currency != store.settings.baseCurrency {
                    Text(store.formatAmount(bill.amount, currency: bill.currency))
                        .font(.system(size: 11, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppTheme.cardSurface(colorScheme))
        )
    }

    private func emptySectionCard(title: String, subtitle: String) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.primaryInk(colorScheme))
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.secondaryInk(colorScheme))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppTheme.cardSurface(colorScheme))
        )
    }
}

// MARK: - 3D Fanned Receipt Ticket Deck

struct ReceiptDeckView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    let items: [TicketDeckItem]
    @Binding var selectedIndex: Int
    var onTapFront: (TicketDeckItem) -> Void

    @State private var dragX: CGFloat = 0

    private let pastelFanLight: [Color] = [
        Color(hex: "#F2D7C9"),
        Color(hex: "#CCE4F0"),
        Color(hex: "#D5D9F4"),
        Color(hex: "#E8D5C4"),
    ]
    private let pastelFanDark: [Color] = [
        Color(hex: "#423029"),
        Color(hex: "#263B48"),
        Color(hex: "#30334C"),
        Color(hex: "#3D352B"),
    ]

    var body: some View {
        let safeIdx = items.isEmpty ? 0 : min(max(selectedIndex, 0), items.count - 1)
        let fanColors = colorScheme == .dark ? pastelFanDark : pastelFanLight

        ZStack {
            if let current = items.indices.contains(safeIdx) ? items[safeIdx] : nil {
                // Background fanned cards (only when there are real entries)
                if !current.isEmptyTodayPlaceholder && items.count > 1 {
                    ForEach([-3, 3, -2, 2, -1, 1], id: \.self) { offset in
                        let absOff = abs(offset)
                        let colorIdx = abs(safeIdx + offset) % fanColors.count
                        TicketStubShape(cornerRadius: 24, notchRadius: 9, notchYRatio: 0.56)
                            .fill(fanColors[colorIdx])
                            .frame(width: 196, height: 214)
                            .scaleEffect(1.0 - CGFloat(absOff) * 0.032)
                            .rotationEffect(.degrees(Double(offset) * 5.2 + Double(dragX) * 0.015), anchor: .bottom)
                            .offset(x: CGFloat(offset) * 14, y: CGFloat(absOff) * 4)
                            .shadow(color: .black.opacity(0.08), radius: 6, y: 4)
                    }
                }

                // Front active ticket stub
                frontTicketCard(current)
                    .offset(x: dragX)
                    .rotationEffect(.degrees(Double(dragX) * 0.05), anchor: .bottom)
                    .onTapGesture {
                        store.hapticImpact(.light)
                        onTapFront(current)
                    }
                    .gesture(
                        DragGesture(minimumDistance: 12)
                            .onChanged { value in
                                dragX = value.translation.width * 0.65
                            }
                            .onEnded { value in
                                let threshold: CGFloat = 46
                                if value.translation.width < -threshold && safeIdx < items.count - 1 {
                                    withAnimation(.spring(response: 0.34, dampingFraction: 0.8)) {
                                        selectedIndex = safeIdx + 1
                                        dragX = 0
                                    }
                                    store.hapticSelection()
                                } else if value.translation.width > threshold && safeIdx > 0 {
                                    withAnimation(.spring(response: 0.34, dampingFraction: 0.8)) {
                                        selectedIndex = safeIdx - 1
                                        dragX = 0
                                    }
                                    store.hapticSelection()
                                } else {
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                                        dragX = 0
                                    }
                                }
                            }
                    )
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func frontTicketCard(_ item: TicketDeckItem) -> some View {
        VStack(spacing: 0) {
            // Top half
            VStack(spacing: 8) {
                if item.isEmptyTodayPlaceholder {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.6, dash: [5, 4]))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme).opacity(0.6))
                        .frame(width: 62, height: 62)
                        .overlay {
                            Image(systemName: "plus")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        }
                } else {
                    BrandIconView(
                        brandID: item.brandID,
                        fallbackSymbol: item.categorySF ?? "fork.knife",
                        fallbackHex: item.accentHex,
                        size: 62,
                        cornerRadius: 16,
                        showBorder: true
                    )
                    .shadow(color: .black.opacity(0.10), radius: 6, y: 3)
                }

                Text(item.title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(item.subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
            }
            .frame(height: 126)

            DashedDividerLine(color: AppTheme.secondaryInk(colorScheme).opacity(0.26))
                .padding(.horizontal, 18)

            // Bottom half
            VStack(spacing: 4) {
                SplitAmountText(
                    amount: item.baseAmount,
                    integerSize: 27,
                    fractionSize: 16,
                    symbolSize: 17,
                    color: item.isEmptyTodayPlaceholder ? AppTheme.secondaryInk(colorScheme) : AppTheme.primaryInk(colorScheme)
                )

                if let orig = item.originalAmount, let cur = item.originalCurrency {
                    Text(store.formatAmount(orig, currency: cur))
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                } else if let countText = item.countText {
                    Text(countText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }
            }
            .frame(height: 88)
        }
        .padding(.horizontal, 12)
        .frame(width: 204, height: 220)
        .background(
            TicketStubShape(cornerRadius: 26, notchRadius: 10, notchYRatio: 0.58)
                .fill(AppTheme.ticketSurface(colorScheme))
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.14), radius: 18, y: 10)
        )
    }
}

// MARK: - Tactile Ruler Scrubber with Red Center Needle

struct DateRulerScrubber: View {
    @Environment(LedgerStore.self) private var store

    let items: [TicketDeckItem]
    @Binding var selectedIndex: Int

    @State private var dragAccum: CGFloat = 0

    private let daySpacing: CGFloat = 52

    var body: some View {
        let cal = Calendar.current
        let safeIdx = items.isEmpty ? 0 : min(max(selectedIndex, 0), items.count - 1)
        let centerDate = items.indices.contains(safeIdx) ? items[safeIdx].date : Date()

        let pastTxDays: Set<Date> = Set(store.transactions.filter { $0.kind == .expense }.map { cal.startOfDay(for: $0.date) })
        let billDays: Set<Date> = Set(store.activeRecurringBills.map { cal.startOfDay(for: $0.nextDueDate) })

        ZStack(alignment: .top) {
            GeometryReader { geo in
                let midX = geo.size.width / 2

                ZStack(alignment: .top) {
                    // Tick marks for -4 ... +4 days around active date
                    ForEach(-4...4, id: \.self) { delta in
                        let dayDate = cal.date(byAdding: .day, value: delta, to: centerDate) ?? centerDate
                        let startDay = cal.startOfDay(for: dayDate)
                        let dayNum = cal.component(.day, from: dayDate)
                        let x = midX + CGFloat(delta) * daySpacing + dragAccum

                        // Major tick + Day number + Event indicator dot/ring
                        VStack(spacing: 4) {
                            Rectangle()
                                .fill(Color.white.opacity(delta == 0 ? 0.0 : 0.72))
                                .frame(width: 1.5, height: 14)

                            Text(dayNum == 1 ? "\(cal.component(.month, from: dayDate))月" : "\(dayNum)")
                                .font(.system(size: 13, weight: delta == 0 ? .bold : .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(delta == 0 ? 1.0 : 0.72))

                            // Indicator underneath day number
                            if billDays.contains(startDay) {
                                Circle()
                                    .strokeBorder(.white.opacity(0.9), lineWidth: 1.4)
                                    .frame(width: 6, height: 6)
                            } else if pastTxDays.contains(startDay) {
                                Circle()
                                    .fill(.white.opacity(0.85))
                                    .frame(width: 4.5, height: 4.5)
                            } else {
                                Color.clear.frame(width: 6, height: 6)
                            }
                        }
                        .position(x: x, y: 26)

                        // 4 minor sub-ticks to the right
                        if delta < 4 {
                            ForEach(1...4, id: \.self) { sub in
                                let sx = x + CGFloat(sub) * (daySpacing / 5.0)
                                Rectangle()
                                    .fill(Color.white.opacity(0.32))
                                    .frame(width: 1, height: 7)
                                    .position(x: sx, y: 11)
                            }
                        }
                    }

                    // Signature Vertical Red Center Needle
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color(hex: "#F04438"))
                        .frame(width: 2.5, height: 24)
                        .position(x: midX, y: 7)
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .white, location: 0.14),
                            .init(color: .white, location: 0.86),
                            .init(color: .clear, location: 1.0),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    dragAccum = value.translation.width * 0.45
                }
                .onEnded { value in
                    let steps = Int((-value.translation.width / 44).rounded())
                    if steps != 0 && !items.isEmpty {
                        let next = min(max(safeIdx + steps, 0), items.count - 1)
                        if next != safeIdx {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                selectedIndex = next
                            }
                            store.hapticSelection()
                        }
                    }
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        dragAccum = 0
                    }
                }
        )
    }
}

// MARK: - Budget Ticket Bar ("已花 15% | 预算还剩")

struct BudgetTicketBarView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    let spent: Double
    let remaining: Double
    let ratio: Double
    let dailyAllowance: Double

    var body: some View {
        let pct = Int((ratio * 100).rounded())
        let clampedFill = max(min(ratio, 1.0), spent > 0 ? 0.24 : 0.20)

        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Remaining diagonal-hatched background
                Rectangle()
                    .fill(AppTheme.elevatedSurface(colorScheme))
                    .overlay {
                        DiagonalHatchView(
                            color: colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                            lineWidth: 2,
                            spacing: 7
                        )
                    }

                // Spent soft purple fill
                Rectangle()
                    .fill(colorScheme == .dark ? AppTheme.budgetSoftDark : AppTheme.budgetSoftLight)
                    .frame(width: geo.size.width * clampedFill)

                // Labels
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("已花 \(pct)%")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.75) : AppTheme.budgetAccent)
                        Text(store.formatAmount(spent))
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(colorScheme == .dark ? .white : AppTheme.budgetAccent)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("预算还剩 · 每天 \(store.formatAmount(dailyAllowance))")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            .lineLimit(1)
                        Text(store.formatAmount(remaining))
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    }
                }
                .padding(.horizontal, 16)
            }
            .clipShape(TicketStubShape(cornerRadius: 16, notchRadius: 6, notchYRatio: 0.5))
        }
        .frame(height: 62)
    }
}

// MARK: - Overview Mini Peelable Account Card

struct OverviewMiniAccountCard: View {
    @Environment(LedgerStore.self) private var store
    let account: Account
    let shortfallInfo: AccountShortfallInfo
    var onTap: () -> Void

    private var isPeeledBinding: Binding<Bool> {
        Binding(
            get: { !store.settings.cardFilmEnabled || store.revealedFilmAccountIDs.contains(account.id) },
            set: { newVal in
                if newVal {
                    store.revealedFilmAccountIDs.insert(account.id)
                } else {
                    store.revealedFilmAccountIDs.remove(account.id)
                }
            }
        )
    }

    var body: some View {
        let fg: Color = account.isLightCardText ? .white : Color(hex: "#1C1C1E")
        let subFg: Color = account.isLightCardText ? .white.opacity(0.82) : Color(hex: "#52525B")

        ZStack(alignment: .topLeading) {
            // Card Gradient
            LinearGradient(
                colors: [Color(hex: account.primaryHex), Color(hex: account.secondaryHex)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Subtle Diagonal Silk Highlight
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.25),
                    .init(color: .white.opacity(0.18), location: 0.50),
                    .init(color: .clear, location: 0.72),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    BrandIconView(
                        brandID: account.brandID,
                        fallbackSymbol: "creditcard.fill",
                        fallbackHex: account.secondaryHex,
                        size: 28,
                        cornerRadius: 14
                    )
                    Text(account.name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(fg)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }

                Spacer()

                HStack(spacing: 6) {
                    SplitAmountText(
                        amount: account.balance,
                        currency: account.currency,
                        integerSize: 20,
                        fractionSize: 13,
                        symbolSize: 14,
                        color: fg
                    )
                    if store.settings.cardFilmEnabled && store.revealedFilmAccountIDs.contains(account.id) {
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                _ = store.revealedFilmAccountIDs.remove(account.id)
                            }
                            store.hapticImpact(.light)
                        } label: {
                            Image(systemName: "eye")
                                .font(.system(size: 12))
                                .foregroundStyle(subFg)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer().frame(height: 6)

                if shortfallInfo.isShort, let d = shortfallInfo.firstShortfallDate {
                    let m = Calendar.current.component(.month, from: d)
                    let day = Calendar.current.component(.day, from: d)
                    Text("\(m)月\(day)日不足 · \(store.formatAmount(shortfallInfo.shortfallAmountInBaseCurrency))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(subFg)
                        .lineLimit(1)
                } else {
                    Text("账单余额充足")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(subFg)
                }
            }
            .padding(14)

            // 3D Protective Peel Film Overlay
            PeelFilmOverlay(
                isCompact: true,
                isLightCardText: account.isLightCardText,
                isPeeledOff: isPeeledBinding
            ) {
                store.hapticImpact(.medium)
            }
        }
        .frame(height: 128)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
        )
        .onTapGesture {
            if isPeeledBinding.wrappedValue {
                onTap()
            }
        }
    }
}

// MARK: - Weekly Mini Bar Chart Bento Card

struct WeeklyMiniChartCard: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    let points: [WeeklyBarPoint]
    let totalSpent: Double

    var body: some View {
        let maxVal = max(points.map { max($0.spent, $0.projected) }.max() ?? 100, 10)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("本周")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                Spacer()
                Text(store.formatAmount(totalSpent))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
            }

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(points) { pt in
                    VStack(spacing: 5) {
                        ZStack(alignment: .bottom) {
                            Capsule()
                                .fill(AppTheme.elevatedSurface(colorScheme))
                                .frame(width: 9, height: 64)

                            if pt.projected > 0 {
                                Capsule()
                                    .fill(Color(hex: "#4B6EE8").opacity(0.25))
                                    .overlay {
                                        DiagonalHatchView(color: Color(hex: "#3B62F6"), lineWidth: 2, spacing: 5)
                                    }
                                    .clipShape(Capsule())
                                    .frame(width: 9, height: max(12, 64 * CGFloat(pt.projected / maxVal)))
                            }

                            if pt.spent > 0 {
                                Capsule()
                                    .fill(AppTheme.budgetAccent)
                                    .frame(width: 9, height: max(9, 64 * CGFloat(pt.spent / maxVal)))
                            }
                        }
                        Text(pt.label)
                            .font(.system(size: 10, weight: pt.isToday ? .bold : .medium))
                            .foregroundStyle(pt.isToday ? AppTheme.primaryInk(colorScheme) : AppTheme.secondaryInk(colorScheme))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(14)
        .frame(height: 132)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppTheme.cardSurface(colorScheme))
        )
    }
}

// MARK: - Bill Shortfall Bento Card

struct BillShortfallBentoCard: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    let shortCount: Int
    let totalGap: Double
    let accountCount: Int
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    // Mini stacked card emblem
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color(hex: "#E5E4F7"))
                            .frame(width: 24, height: 18)
                            .offset(x: 8)
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color(hex: "#3846B8"))
                            .frame(width: 26, height: 20)
                    }
                    Spacer()
                    Text(accountCount == 0 ? "0 个账户" : (shortCount > 0 ? "\(shortCount) 张不足" : "余额充足"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(shortCount > 0 ? AppTheme.secondaryInk(colorScheme) : AppTheme.incomeGreen)
                }

                Spacer()

                Text("账单缺口")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))

                if shortCount > 0 {
                    SplitAmountText(
                        amount: totalGap,
                        integerSize: 21,
                        fractionSize: 13,
                        symbolSize: 14,
                        color: AppTheme.warningOrange
                    )
                } else {
                    Text(store.formatAmount(0))
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    Text("账单都够扣")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.incomeGreen)
                }

                Spacer().frame(height: 8)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(AppTheme.elevatedSurface(colorScheme))
                        Capsule()
                            .fill(shortCount > 0 ? AppTheme.warningOrange : AppTheme.incomeGreen)
                            .frame(width: geo.size.width * (shortCount > 0 ? 0.34 : 1.0))
                    }
                }
                .frame(height: 5)
            }
            .padding(14)
            .frame(height: 132)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(AppTheme.cardSurface(colorScheme))
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Quick Log Editor & Manager Sheets

struct QuickLogEditorSheet: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let warningBanner: String?
    @State private var name: String
    @State private var amountText: String
    @State private var categoryID: String
    @State private var accountID: UUID?
    @State private var merchantName: String?
    @State private var brandID: String?
    let templateID: UUID
    let onSave: (QuickLogTemplate) -> Void
    let onDelete: () -> Void

    init(template: QuickLogTemplate, warningBanner: String?, onSave: @escaping (QuickLogTemplate) -> Void, onDelete: @escaping () -> Void) {
        self.templateID = template.id
        self.warningBanner = warningBanner
        _name = State(initialValue: template.name)
        _amountText = State(initialValue: String(format: "%.2f", template.amount))
        _categoryID = State(initialValue: template.categoryID)
        _accountID = State(initialValue: template.accountID)
        _merchantName = State(initialValue: template.merchantName)
        _brandID = State(initialValue: template.brandID)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        let cat = store.category(for: categoryID)
        let accName = store.account(for: accountID)?.name ?? "未选账户"

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let warningBanner {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(AppTheme.warningOrange)
                            Text(warningBanner)
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(AppTheme.cardSurface(colorScheme))
                        )
                    }

                    // Live preview pill
                    HStack {
                        Spacer()
                        HStack(spacing: 10) {
                            BrandIconView(brandID: brandID, fallbackSymbol: cat.sfSymbol, fallbackHex: cat.colorHex, size: 36, cornerRadius: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(name.isEmpty ? "快捷模板" : name)
                                    .font(.system(size: 14, weight: .bold))
                                Text("\(store.settings.baseCurrency.symbol)\(amountText) · \(accName)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 18).fill(AppTheme.cardSurface(colorScheme)))
                        Spacer()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("名字").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                        TextField("例如：矿泉水、瑞幸咖啡", text: $name)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 14).fill(AppTheme.elevatedSurface(colorScheme)))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("每次花多少").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                        TextField("0.00", text: $amountText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 14).fill(AppTheme.elevatedSurface(colorScheme)))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("分类").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(store.categories.filter { $0.kind == .expense }) { c in
                                    Button {
                                        categoryID = c.id
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: c.sfSymbol).font(.system(size: 13))
                                            Text(c.name).font(.system(size: 13, weight: .semibold))
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 9)
                                        .foregroundStyle(categoryID == c.id ? .white : AppTheme.primaryInk(colorScheme))
                                        .background(Capsule().fill(categoryID == c.id ? Color.primary : AppTheme.elevatedSurface(colorScheme)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("在哪买（可不选，选了用它的图标）").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Button {
                                    merchantName = nil
                                    brandID = nil
                                } label: {
                                    Text("不选")
                                        .font(.system(size: 13, weight: .semibold))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 9)
                                        .foregroundStyle(brandID == nil ? .white : AppTheme.primaryInk(colorScheme))
                                        .background(Capsule().fill(brandID == nil ? Color.primary : AppTheme.elevatedSurface(colorScheme)))
                                }
                                .buttonStyle(.plain)

                                ForEach(BrandCatalog.commonMerchants, id: \.brandID) { m in
                                    Button {
                                        merchantName = m.name
                                        brandID = m.brandID
                                    } label: {
                                        HStack(spacing: 6) {
                                            BrandIconView(brandID: m.brandID, size: 20, cornerRadius: 10)
                                            Text(m.name).font(.system(size: 13, weight: .semibold))
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .foregroundStyle(brandID == m.brandID ? .white : AppTheme.primaryInk(colorScheme))
                                        .background(Capsule().fill(brandID == m.brandID ? Color.primary : AppTheme.elevatedSurface(colorScheme)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("用什么付").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], alignment: .leading, spacing: 8) {
                            ForEach(store.accounts) { acc in
                                Button {
                                    accountID = acc.id
                                } label: {
                                    HStack(spacing: 6) {
                                        BrandIconView(brandID: acc.brandID, fallbackSymbol: "creditcard", fallbackHex: acc.primaryHex, size: 22, cornerRadius: 11)
                                        Text(acc.name)
                                            .font(.system(size: 13, weight: .semibold))
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .foregroundStyle(accountID == acc.id ? .white : AppTheme.primaryInk(colorScheme))
                                    .background(Capsule().fill(accountID == acc.id ? Color.primary : AppTheme.elevatedSurface(colorScheme)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        Button(role: .destructive) {
                            onDelete()
                        } label: {
                            Text("删除")
                                .font(.system(size: 15, weight: .semibold))
                                .frame(width: 84, height: 50)
                                .background(Capsule().fill(AppTheme.elevatedSurface(colorScheme)))
                        }

                        Button {
                            let val = Double(amountText) ?? 0
                            let finalName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                            onSave(QuickLogTemplate(
                                id: templateID,
                                name: finalName.isEmpty ? "快捷消费" : finalName,
                                amount: max(val, 0.01),
                                categoryID: categoryID,
                                accountID: accountID,
                                merchantName: merchantName,
                                brandID: brandID
                            ))
                        } label: {
                            Text("保存")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(Capsule().fill(Color.primary))
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(20)
            }
            .background(AppTheme.pageBackground(colorScheme))
            .navigationTitle("编辑随手记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

struct QuickLogManagerSheet: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editing: QuickLogTemplate? = nil

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.quickLogs) { tpl in
                    Button {
                        editing = tpl
                    } label: {
                        HStack(spacing: 12) {
                            let cat = store.category(for: tpl.categoryID)
                            BrandIconView(brandID: tpl.brandID, fallbackSymbol: cat.sfSymbol, fallbackHex: cat.colorHex, size: 36, cornerRadius: 10)
                            VStack(alignment: .leading) {
                                Text(tpl.name).font(.headline).foregroundStyle(.primary)
                                Text(store.account(for: tpl.accountID)?.name ?? "未绑定账户")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(store.formatAmount(tpl.amount, forceVisible: true))
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.primary)
                        }
                    }
                }
                .onDelete { idxSet in
                    for i in idxSet {
                        store.deleteQuickLog(store.quickLogs[i].id)
                    }
                }
            }
            .navigationTitle("管理随手记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editing = QuickLogTemplate(name: "", amount: 15, categoryID: "coffee", accountID: store.accounts.first?.id)
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(item: $editing) { tpl in
                QuickLogEditorSheet(template: tpl, warningBanner: nil) { updated in
                    store.saveQuickLog(updated)
                    editing = nil
                } onDelete: {
                    store.deleteQuickLog(tpl.id)
                    editing = nil
                }
            }
        }
    }
}
