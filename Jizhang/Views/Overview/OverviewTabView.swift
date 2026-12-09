import SwiftUI

struct OverviewTabView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    @Binding var selectedTab: RootTab
    var onOpenAdd: () -> Void
    var onOpenAssistant: () -> Void

    // Continuous floating-point progress (0 ... items.count - 1) shared by Poker Deck & Gear Ruler!
    @State private var deckProgress: CGFloat = 0
    @State private var didCenterOnToday: Bool = false
    @State private var selectedBillForDetail: RecurringBill? = nil
    @State private var showRecurringList: Bool = false

    private var deckItems: [TicketDeckItem] {
        store.ticketDeckItems()
    }

    private var nearestIndex: Int {
        guard !deckItems.isEmpty else { return 0 }
        return min(max(Int(deckProgress.rounded()), 0), deckItems.count - 1)
    }

    private var activeDeckItem: TicketDeckItem? {
        guard deckItems.indices.contains(nearestIndex) else { return nil }
        return deckItems[nearestIndex]
    }

    private var heroAccentColor: Color {
        Color(hex: activeDeckItem?.accentHex ?? "#B8734B")
    }

    var body: some View {
        ZStack(alignment: .top) {
            ambientBackdrop
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    heroSection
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
        .onAppear {
            if !didCenterOnToday {
                didCenterOnToday = true
                if let todayIdx = deckItems.firstIndex(where: { $0.dayOffsetFromToday == 0 }) {
                    deckProgress = CGFloat(todayIdx)
                }
            }
        }
        .onChange(of: deckItems.count) { _, newCount in
            let maxIdx = CGFloat(max(newCount - 1, 0))
            if deckProgress > maxIdx {
                deckProgress = maxIdx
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
            .animation(.easeInOut(duration: 0.36), value: activeDeckItem?.accentHex)
        }
    }

    // MARK: - Hero Section (Header + Poker-Fan Deck + Gear-Ratchet Ruler)

    private var heroSection: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.relativeDayHeadline(offset: activeDeckItem?.dayOffsetFromToday ?? 0))
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.22), value: nearestIndex)

                    if let d = activeDeckItem?.date {
                        Text("\(store.weekdayChinese(d)) · \(Calendar.current.component(.month, from: d))月\(Calendar.current.component(.day, from: d))日")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.84))
                    }
                }

                Spacer()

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

            // Silky Poker-Card Fan Deck
            PokerFanReceiptDeckView(
                items: deckItems,
                progress: $deckProgress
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
            .frame(height: 236)

            // Continuous Gear-Ratchet Ruler Scrubber (1:1 synced with deckProgress!)
            GearRatchetRulerScrubber(
                items: deckItems,
                progress: $deckProgress
            )
            .frame(height: 54)
            .padding(.bottom, 10)
        }
    }

    // MARK: - Dashboard Sheet (QuickLog Removed per Notion #3)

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

            // Featured Peelable Account Preview Cards (or Add Account Prompt when empty)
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
            } else {
                Button {
                    selectedTab = .wallet
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "wallet.bifold.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(AppTheme.budgetAccent)
                            .frame(width: 40, height: 40)
                            .background(RoundedRectangle(cornerRadius: 12).fill(AppTheme.budgetAccent.opacity(0.12)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("添加你的第一个账户")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                            Text("储蓄卡、支付宝、微信或外区 Apple Store")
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

            // Recent Transactions (Date only — NO HH:mm!)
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
                    emptySectionCard(title: "还没有流水记录", subtitle: "点右上角 + 号或用 AI 识图记下第一笔账单")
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
        for s in shortfalls.prefix(2) { picked.append(s.account) }
        for acc in store.accounts where !picked.contains(where: { $0.id == acc.id }) && picked.count < 2 {
            picked.append(acc)
        }
        return picked
    }

    private func recentTransactionRow(_ tx: TransactionRecord) -> some View {
        let cat = store.category(for: tx.categoryID)
        let dateLabel = store.formattedMonthDay(tx.date)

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
                Text("\(dateLabel)\(tx.note.isEmpty ? "" : " · \(tx.note)")")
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
                    .foregroundStyle(tx.kind == .income ? AppTheme.incomeGreen : Color(hex: "#D93829"))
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

// MARK: - Silky Poker-Card Fan Receipt Deck (Notion #1 & #2)

struct PokerFanReceiptDeckView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    let items: [TicketDeckItem]
    @Binding var progress: CGFloat
    var onTapFront: (TicketDeckItem) -> Void

    @State private var dragStartProgress: CGFloat? = nil
    @State private var lastCrossedInt: Int = 0

    private let pastelFanLight: [Color] = [
        Color(hex: "#F4DCD0"),
        Color(hex: "#CDE5F2"),
        Color(hex: "#D9DDF6"),
        Color(hex: "#ECDBC9"),
    ]
    private let pastelFanDark: [Color] = [
        Color(hex: "#3A2C26"),
        Color(hex: "#253642"),
        Color(hex: "#2D3047"),
        Color(hex: "#383128"),
    ]

    var body: some View {
        let count = items.count
        let fanColors = colorScheme == .dark ? pastelFanDark : pastelFanLight

        ZStack {
            // Subtle decorative fan backing cards when there is only 1 real card (not empty)
            if count == 1, let only = items.first, !only.isEmptyTodayPlaceholder {
                ForEach([-2, 2, -1, 1], id: \.self) { slot in
                    TicketStubShape(cornerRadius: 24, notchRadius: 9, notchYRatio: 0.58)
                        .fill(fanColors[abs(slot) % fanColors.count])
                        .frame(width: 196, height: 214)
                        .scaleEffect(1.0 - CGFloat(abs(slot)) * 0.04)
                        .rotationEffect(.degrees(Double(slot) * 6.5), anchor: .bottom)
                        .offset(x: CGFloat(slot) * 16, y: CGFloat(abs(slot)) * 5)
                        .shadow(color: .black.opacity(0.08), radius: 6, y: 4)
                }
            }

            // Render every real card smoothly positioned along a continuous poker-card fan arc!
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                let delta = CGFloat(idx) - progress
                let absDelta = abs(delta)

                if absDelta < 3.6 {
                    // Poker fan mathematics: bottom-anchored circular arc spread
                    let clampedDelta = max(-3.2, min(3.2, delta))
                    let angleDeg = Double(clampedDelta) * 10.5
                    let arcX = clampedDelta * 48.0 - (clampedDelta * absDelta) * 4.5
                    let arcY = absDelta * absDelta * 4.5 + absDelta * 6.0
                    let scale = max(0.82, 1.0 - absDelta * 0.055)
                    let opacity = max(0.0, 1.0 - max(0, absDelta - 2.3) * 0.9)
                    let isFront = absDelta < 0.35

                    ticketCardBody(item, tintOverride: isFront ? nil : fanColors[idx % fanColors.count], dimFactor: min(absDelta, 1.0))
                        .scaleEffect(scale)
                        .rotationEffect(.degrees(angleDeg), anchor: .bottom)
                        .offset(x: arcX, y: arcY)
                        .opacity(opacity)
                        .zIndex(100.0 - Double(absDelta) * 10.0)
                        .onTapGesture {
                            if isFront {
                                store.hapticImpact(.light)
                                onTapFront(item)
                            } else {
                                withAnimation(.interpolatingSpring(stiffness: 230, damping: 24)) {
                                    progress = CGFloat(idx)
                                }
                                store.hapticSelection()
                            }
                        }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .gesture(
            HorizontalPanGesture(
                horizontalBias: 0.9,
                onChanged: { translation, _ in
                    if dragStartProgress == nil {
                        dragStartProgress = progress
                        lastCrossedInt = Int(progress.rounded())
                    }
                    let start = dragStartProgress ?? 0
                    let raw = start - translation.width / 155.0
                    let maxP = CGFloat(max(count - 1, 0))
                    // Smooth elastic rubber-banding beyond edges (also works nicely when count == 1!)
                    let clamped: CGFloat
                    if raw < 0 {
                        clamped = raw * 0.28
                    } else if raw > maxP {
                        clamped = maxP + (raw - maxP) * 0.28
                    } else {
                        clamped = raw
                    }
                    progress = clamped

                    if count > 1 {
                        let rounded = min(max(Int(clamped.rounded()), 0), count - 1)
                        if rounded != lastCrossedInt {
                            lastCrossedInt = rounded
                            store.hapticSelection()
                        }
                    }
                },
                onEnded: { translation, velocity in
                    let start = dragStartProgress ?? progress
                    dragStartProgress = nil
                    let maxP = CGFloat(max(count - 1, 0))
                    let projected = start - (translation.width + velocity.x * 0.16) / 155.0
                    let target = min(max(projected.rounded(), 0), maxP)
                    withAnimation(.interpolatingSpring(stiffness: 220, damping: 23)) {
                        progress = target
                    }
                }
            )
        )
    }

    private func ticketCardBody(_ item: TicketDeckItem, tintOverride: Color?, dimFactor: CGFloat) -> some View {
        let cardFill: Color = {
            if let tint = tintOverride, dimFactor > 0.45 {
                return tint
            }
            return AppTheme.ticketSurface(colorScheme)
        }()

        return VStack(spacing: 0) {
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
                    // Stacked Tilted Icons (Notion #2: priority top icon + slightly tilted background icons!)
                    ZStack {
                        ForEach(Array(item.backIcons.enumerated().reversed()), id: \.offset) { bIdx, badge in
                            let tilt: Double = bIdx == 0 ? -13.0 : 12.0
                            let xOff: CGFloat = bIdx == 0 ? -10 : 10
                            let yOff: CGFloat = bIdx == 0 ? -2 : -1
                            BrandIconView(
                                brandID: badge.brandID,
                                fallbackSymbol: badge.sfSymbol ?? "tag.fill",
                                fallbackHex: badge.hex,
                                size: 54,
                                cornerRadius: 14,
                                showBorder: true
                            )
                            .rotationEffect(.degrees(tilt))
                            .offset(x: xOff, y: yOff)
                            .shadow(color: .black.opacity(0.10), radius: 4, y: 2)
                        }

                        BrandIconView(
                            brandID: item.primaryIcon.brandID,
                            fallbackSymbol: item.primaryIcon.sfSymbol ?? "fork.knife",
                            fallbackHex: item.primaryIcon.hex,
                            size: 62,
                            cornerRadius: 16,
                            showBorder: true
                        )
                        .shadow(color: .black.opacity(0.14), radius: 7, y: 3)
                    }
                    .frame(height: 66)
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
            .frame(height: 128)

            DashedDividerLine(color: AppTheme.secondaryInk(colorScheme).opacity(0.26))
                .padding(.horizontal, 18)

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
            .frame(height: 86)
        }
        .padding(.horizontal, 12)
        .frame(width: 204, height: 222)
        .background(
            TicketStubShape(cornerRadius: 26, notchRadius: 10, notchYRatio: 0.58)
                .fill(cardFill)
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.14), radius: 16, y: 9)
        )
    }
}

// MARK: - Continuous Mechanical Gear-Ratchet Ruler Scrubber (Notion #1)

struct GearRatchetRulerScrubber: View {
    @Environment(LedgerStore.self) private var store

    let items: [TicketDeckItem]
    @Binding var progress: CGFloat

    @State private var dragStartProgress: CGFloat? = nil
    @State private var lastGearSubTick: Int = 0

    private let stepSpacing: CGFloat = 62 // Distance between consecutive card notches on the ruler

    var body: some View {
        let cal = Calendar.current
        let count = max(items.count, 1)

        ZStack(alignment: .top) {
            GeometryReader { geo in
                let midX = geo.size.width / 2

                ZStack(alignment: .top) {
                    // Render ticks smoothly shifted by -progress * stepSpacing (120Hz zero-stutter!)
                    let visibleStart = -4
                    let visibleEnd = count + 4

                    ForEach(visibleStart...visibleEnd, id: \.self) { slot in
                        let x = midX + (CGFloat(slot) - progress) * stepSpacing
                        let isNearCenter = abs(CGFloat(slot) - progress) < 0.35
                        let item: TicketDeckItem? = (slot >= 0 && slot < items.count) ? items[slot] : nil
                        let fallbackDate = cal.date(byAdding: .day, value: slot, to: cal.startOfDay(for: Date())) ?? Date()
                        let displayDate = item?.date ?? fallbackDate
                        let dayNum = cal.component(.day, from: displayDate)

                        if x > -70 && x < geo.size.width + 70 {
                            VStack(spacing: 4) {
                                Rectangle()
                                    .fill(Color.white.opacity(isNearCenter ? 0.0 : (item != nil ? 0.85 : 0.40)))
                                    .frame(width: item != nil ? 1.8 : 1.2, height: item != nil ? 15 : 11)

                                Text(dayNum == 1 ? "\(cal.component(.month, from: displayDate))月" : "\(dayNum)")
                                    .font(.system(size: isNearCenter ? 14 : 12.5, weight: isNearCenter ? .black : .medium, design: .rounded))
                                    .foregroundStyle(.white.opacity(isNearCenter ? 1.0 : (item != nil ? 0.86 : 0.45)))

                                if let item {
                                    if item.isUpcomingBill {
                                        Circle()
                                            .strokeBorder(.white.opacity(0.95), lineWidth: 1.5)
                                            .frame(width: 6, height: 6)
                                    } else if !item.isEmptyTodayPlaceholder {
                                        Circle()
                                            .fill(.white.opacity(0.9))
                                            .frame(width: 5, height: 5)
                                    } else {
                                        Circle()
                                            .strokeBorder(.white.opacity(0.55), lineWidth: 1.2)
                                            .frame(width: 5, height: 5)
                                    }
                                } else {
                                    Color.clear.frame(width: 6, height: 6)
                                }
                            }
                            .position(x: x, y: 27)

                            // 4 fine gear sub-ticks between major notches
                            ForEach(1...4, id: \.self) { sub in
                                let sx = x + CGFloat(sub) * (stepSpacing / 5.0)
                                Rectangle()
                                    .fill(Color.white.opacity(0.32))
                                    .frame(width: 1, height: sub == 2 || sub == 3 ? 8.5 : 6.5)
                                    .position(x: sx, y: 11)
                            }
                        }
                    }

                    // Fixed Red Center Needle
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color(hex: "#F04438"))
                        .frame(width: 2.6, height: 24)
                        .position(x: midX, y: 8)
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
            HorizontalPanGesture(
                horizontalBias: 0.85,
                onChanged: { translation, _ in
                    if dragStartProgress == nil {
                        dragStartProgress = progress
                        lastGearSubTick = Int((progress * 5.0).rounded())
                    }
                    let start = dragStartProgress ?? 0
                    let raw = start - translation.width / stepSpacing
                    let maxP = CGFloat(max(items.count - 1, 0))
                    let clamped: CGFloat
                    if raw < 0 {
                        clamped = raw * 0.25
                    } else if raw > maxP {
                        clamped = maxP + (raw - maxP) * 0.25
                    } else {
                        clamped = raw
                    }
                    progress = clamped

                    // Mechanical gear-ratchet haptic tick on EVERY 1/5 sub-tick!
                    let subTick = Int((clamped * 5.0).rounded())
                    if subTick != lastGearSubTick {
                        lastGearSubTick = subTick
                        if subTick % 5 == 0 {
                            store.hapticGearTick(intensity: 0.85)
                        } else {
                            store.hapticGearTick(intensity: 0.36)
                        }
                    }
                },
                onEnded: { translation, velocity in
                    let start = dragStartProgress ?? progress
                    dragStartProgress = nil
                    let maxP = CGFloat(max(items.count - 1, 0))
                    let projected = start - (translation.width + velocity.x * 0.14) / stepSpacing
                    let target = min(max(projected.rounded(), 0), maxP)
                    withAnimation(.interpolatingSpring(stiffness: 230, damping: 24)) {
                        progress = target
                    }
                }
            )
        )
    }
}

// MARK: - Budget Ticket Bar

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
                Rectangle()
                    .fill(AppTheme.elevatedSurface(colorScheme))
                    .overlay {
                        DiagonalHatchView(
                            color: colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06),
                            lineWidth: 2,
                            spacing: 7
                        )
                    }

                Rectangle()
                    .fill(colorScheme == .dark ? AppTheme.budgetSoftDark : AppTheme.budgetSoftLight)
                    .frame(width: geo.size.width * clampedFill)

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

// MARK: - Overview Mini Peelable Account Card (with Upgraded 3D Realistic Peel Film!)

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
            LinearGradient(
                colors: [Color(hex: account.primaryHex), Color(hex: account.secondaryHex)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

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

            PeelFilmOverlay(
                isCompact: true,
                isLightCardText: account.isLightCardText,
                isPeeledOff: isPeeledBinding
            ) {
                store.hapticGearTick(intensity: 0.35)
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
