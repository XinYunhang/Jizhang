import SwiftUI

struct CalendarTabView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var onOpenAdd: () -> Void

    @State private var displayedMonth: Date = Date()
    @State private var selectedDay: Date = Calendar.current.startOfDay(for: Date())
    @State private var showYearView: Bool = false
    @State private var selectedBillForDetail: RecurringBill? = nil
    @State private var editingTransaction: TransactionRecord? = nil
    @State private var isMonthlyLedgerExpanded: Bool = false // Collapsed by default

    private let cal = Calendar.current

    private var monthNumber: Int { cal.component(.month, from: displayedMonth) }
    private var yearNumber: Int { cal.component(.year, from: displayedMonth) }
    private var isCurrentYear: Bool { yearNumber == cal.component(.year, from: Date()) }

    private var monthTitle: String {
        isCurrentYear ? "\(monthNumber)月" : "\(yearNumber)年\(monthNumber)月"
    }

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: colorScheme == .dark ? Color(hex: "#16202C") : Color(hex: "#4A596B"), location: 0.0),
                    .init(color: colorScheme == .dark ? Color(hex: "#12171F") : Color(hex: "#7E8FA3"), location: 0.28),
                    .init(color: AppTheme.pageBackground(colorScheme), location: 0.54),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Oversized faint month watermark
            Text("\(monthNumber)")
                .font(.system(size: 168, weight: .black, design: .rounded))
                .foregroundStyle(.white.opacity(colorScheme == .dark ? 0.05 : 0.14))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 18)
                .offset(y: 44)
                .allowsHitTesting(false)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    calendarHeader

                    // Water-Caustics Liquid Glass Calendar with Sliding Glass Square Selector
                    WaterCausticsCalendarCard(
                        displayedMonth: displayedMonth,
                        selectedDay: $selectedDay,
                        onSwipeMonth: { delta in shiftMonth(delta) }
                    )
                    .padding(.horizontal, 16)

                    // Selected Day Header (Income Green + Expense Red) + Tilted Tinted Stub Rows
                    selectedDaySection
                        .padding(.horizontal, 18)

                    // Collapsible Monthly Ledger (Collapsed by Default!)
                    monthlyLedgerSection
                        .padding(.horizontal, 18)
                }
                .padding(.bottom, 120)
            }
        }
        .sheet(isPresented: $showYearView) {
            YearCalendarView(year: yearNumber) { pickedMonth in
                displayedMonth = pickedMonth
                selectedDay = pickedMonth
                showYearView = false
            }
        }
        .sheet(item: $selectedBillForDetail) { bill in
            BillDetailView(billID: bill.id)
        }
        .sheet(item: $editingTransaction) { tx in
            TransactionEditorSheet(transaction: tx)
        }
    }

    // MARK: - Header (Notion #7: Monthly Net Income without '+', negative shows '-')

    private var calendarHeader: some View {
        let mSpent = store.monthlyExpense(for: displayedMonth)
        let mIncome = store.monthlyIncome(for: displayedMonth)
        let mNet = mIncome - mSpent
        let mCount = store.monthlyTransactionCount(for: displayedMonth)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 12) {
                    Button { shiftMonth(-1) } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)

                    Text(monthTitle)
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())

                    Button { shiftMonth(1) } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                GlassEffectContainer(spacing: 10) {
                    HStack(spacing: 10) {
                        Button {
                            store.hapticImpact(.light)
                            showYearView = true
                        } label: {
                            Text("年")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                        }
                        .glassEffect(.regular.interactive(), in: Circle())

                        Button {
                            store.hapticImpact(.light)
                            onOpenAdd()
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                        }
                        .glassEffect(.regular.interactive(), in: Circle())
                    }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("\(mCount) 笔 · 本月净收益")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.78))

                HStack(alignment: .firstTextBaseline) {
                    // Positive shows ¥xxxx (no '+'), Negative shows -¥xxxx
                    SplitAmountText(
                        amount: mNet,
                        integerSize: 32,
                        fractionSize: 19,
                        symbolSize: 21,
                        color: .white
                    )
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("收 \(store.formatAmount(mIncome))")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(hex: "#86EFAC"))
                        Text("支 \(store.formatAmount(mSpent))")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(hex: "#FCA5A5"))
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    // MARK: - Selected Day Details (Notion #8: Right shows Income Green + Expense Red)

    private var selectedDaySection: some View {
        let dayTxs = store.transactions.filter { cal.isDate($0.date, inSameDayAs: selectedDay) }
        let dayBills = billsOccurring(on: selectedDay)
        let dayIncome = dayTxs.filter { $0.kind == .income }.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }
        let dayExpense = dayTxs.filter { $0.kind == .expense }.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text(store.formattedShortDateWeekday(selectedDay) + (cal.isDateInToday(selectedDay) ? " · 今天" : ""))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                Spacer()
                // Always display daily Income (Green) and Expense (Red) clearly on the right
                HStack(spacing: 10) {
                    if dayIncome > 0 || (dayIncome == 0 && dayExpense == 0 && !dayTxs.isEmpty) {
                        Text("收 \(store.formatAmount(dayIncome))")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.incomeGreen)
                    }
                    if dayExpense > 0 {
                        Text("支 \(store.formatAmount(dayExpense))")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.expenseCoral)
                    }
                }
            }

            if dayBills.isEmpty && dayTxs.isEmpty {
                Text("这天没有待扣账单或消费记录")
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(RoundedRectangle(cornerRadius: 20).fill(AppTheme.cardSurface(colorScheme)))
            } else {
                VStack(spacing: 14) {
                    ForEach(dayBills) { bill in
                        Button {
                            selectedBillForDetail = bill
                        } label: {
                            TornTicketBillRow(bill: bill)
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(dayTxs) { tx in
                        Button {
                            editingTransaction = tx
                        } label: {
                            TornTicketTransactionRow(transaction: tx)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("编辑账单") {
                                editingTransaction = tx
                            }
                            Button("删除这笔记录", role: .destructive) {
                                store.deleteTransaction(tx.id)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Collapsible Monthly Ledger (Notion #10 & #12: collapsed by default, date only!)

    private var monthlyLedgerSection: some View {
        let monthTxs = store.transactions(inMonthOf: displayedMonth)
        let net = store.monthlyIncome(for: displayedMonth) - store.monthlyExpense(for: displayedMonth)

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    isMonthlyLedgerExpanded.toggle()
                }
                store.hapticSelection()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(monthTitle)流水")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AppTheme.primaryInk(colorScheme))
                        Text("\(monthTxs.count) 笔 · 净收益 \(store.formatAmount(net))")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Text(isMonthlyLedgerExpanded ? "收起" : "展开")
                            .font(.system(size: 12, weight: .semibold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .bold))
                            .rotationEffect(.degrees(isMonthlyLedgerExpanded ? 180 : 0))
                    }
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .buttonStyle(.plain)

            if isMonthlyLedgerExpanded {
                if monthTxs.isEmpty {
                    Divider().padding(.horizontal, 16)
                    Text("本月还没有流水记录")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                } else {
                    Divider().padding(.horizontal, 16)
                    VStack(spacing: 0) {
                        ForEach(Array(monthTxs.enumerated()), id: \.element.id) { idx, tx in
                            let cat = store.category(for: tx.categoryID)
                            Button {
                                editingTransaction = tx
                            } label: {
                                HStack(spacing: 12) {
                                    BrandIconView(brandID: tx.brandID, fallbackSymbol: cat.sfSymbol, fallbackHex: cat.colorHex, size: 36, cornerRadius: 10)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tx.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(AppTheme.primaryInk(colorScheme))
                                        Text(store.formattedDateTime(tx.date)).font(.system(size: 11)).foregroundStyle(AppTheme.secondaryInk(colorScheme))
                                    }
                                    Spacer()
                                    let signed = tx.kind == .income ? tx.amount : -tx.amount
                                    Text(store.formatAmount(signed, currency: tx.currency, signed: true))
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(tx.kind == .income ? AppTheme.incomeGreen : AppTheme.expenseCoral)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 11)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if idx < monthTxs.count - 1 {
                                Divider().padding(.leading, 62)
                            }
                        }
                    }
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
    }

    // MARK: - Helpers

    private func formattedMonthDay(_ date: Date) -> String {
        "\(cal.component(.month, from: date))月\(cal.component(.day, from: date))日"
    }

    private func shiftMonth(_ delta: Int) {
        if let next = cal.date(byAdding: .month, value: delta, to: displayedMonth) {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                displayedMonth = next
                if let firstDay = cal.date(from: cal.dateComponents([.year, .month], from: next)) {
                    selectedDay = firstDay
                }
            }
            store.hapticSelection()
        }
    }

    private func billsOccurring(on day: Date) -> [RecurringBill] {
        let targetDay = cal.component(.day, from: day)
        let targetMonth = cal.component(.month, from: day)
        return store.activeRecurringBills.filter { bill in
            switch bill.cycle {
            case .monthly:
                return cal.component(.day, from: bill.nextDueDate) == targetDay
            case .yearly:
                return cal.component(.day, from: bill.nextDueDate) == targetDay &&
                       cal.component(.month, from: bill.nextDueDate) == targetMonth
            default:
                return cal.isDate(bill.nextDueDate, inSameDayAs: day)
            }
        }
    }
}

// MARK: - Water-Caustics Liquid Glass Calendar Grid (Notion #6: Sliding Glass Square + Stacked Icons + Rich Caustics)

struct WaterCausticsCalendarCard: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    let displayedMonth: Date
    @Binding var selectedDay: Date
    var onSwipeMonth: (Int) -> Void

    @Namespace private var glassSelectionNS
    private let cal = Calendar.current
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    var body: some View {
        let days = makeMonthGridDates()

        ZStack {
            // Upgraded Dual-Octave Voronoi Water-Caustics Metal Shader
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                let t = Float(timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000))
                let darkFlag: Float = colorScheme == .dark ? 1.0 : 0.0
                Rectangle()
                    .fill(Color.white)
                    .visualEffect { content, proxy in
                        content.colorEffect(
                            ShaderLibrary.waterCaustics(
                                .float2(proxy.size),
                                .float(t),
                                .float(darkFlag)
                            )
                        )
                    }
            }

            VStack(spacing: 10) {
                HStack {
                    ForEach(weekdays, id: \.self) { w in
                        Text(w)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.72) : Color.black.opacity(0.55))
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 14)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                    ForEach(Array(days.enumerated()), id: \.offset) { _, maybeDate in
                        if let date = maybeDate {
                            dayCell(date)
                        } else {
                            Color.clear.frame(height: 48)
                        }
                    }
                }
                .padding(.bottom, 14)
            }
            .padding(.horizontal, 10)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.28 : 0.90), lineWidth: 2)
        )
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.12), radius: 16, y: 8)
        .gesture(
            HorizontalPanGesture(
                horizontalBias: 1.1,
                onChanged: { _, _ in },
                onEnded: { translation, velocity in
                    let totalX = translation.width + velocity.x * 0.12
                    if totalX < -56 {
                        onSwipeMonth(1)
                    } else if totalX > 56 {
                        onSwipeMonth(-1)
                    }
                }
            )
        )
    }

    private func dayCell(_ date: Date) -> some View {
        let dayNum = cal.component(.day, from: date)
        let isSelected = cal.isDate(date, inSameDayAs: selectedDay)
        let isToday = cal.isDateInToday(date)

        let dayBills = store.activeRecurringBills.filter { bill in
            switch bill.cycle {
            case .monthly:
                return cal.component(.day, from: bill.nextDueDate) == dayNum
            case .yearly:
                return cal.component(.day, from: bill.nextDueDate) == dayNum &&
                       cal.component(.month, from: bill.nextDueDate) == cal.component(.month, from: date)
            default:
                return cal.isDate(bill.nextDueDate, inSameDayAs: date)
            }
        }

        let dayTxs = store.transactions
            .filter { cal.isDate($0.date, inSameDayAs: date) }
            .sorted { $0.date < $1.date }

        let daySpent = dayTxs.filter { $0.kind == .expense }.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }
        let dayIncome = dayTxs.filter { $0.kind == .income }.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }

        // Layered cell strategy:
        // 1) Days with recurring bills -> brand icons (stacked if multiple)
        // 2) Days with regular spending/income -> day number + compact daily amount + soft spending heat tint
        // 3) Quiet days -> clean day number
        let billBadges: [StackedIconBadge] = dayBills.map {
            StackedIconBadge(brandID: $0.brandID, sfSymbol: "repeat", hex: $0.accentHex)
        }

        let heatFill: Color = {
            if daySpent >= 300 { return AppTheme.expenseCoral.opacity(colorScheme == .dark ? 0.24 : 0.16) }
            if daySpent >= 60 { return AppTheme.expenseCoral.opacity(colorScheme == .dark ? 0.15 : 0.09) }
            if daySpent > 0 { return AppTheme.expenseCoral.opacity(colorScheme == .dark ? 0.09 : 0.05) }
            if dayIncome > 0 { return AppTheme.incomeGreen.opacity(colorScheme == .dark ? 0.16 : 0.10) }
            return .clear
        }()

        return Button {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.78)) {
                selectedDay = cal.startOfDay(for: date)
            }
            store.hapticSelection()
        } label: {
            ZStack {
                if !isSelected && billBadges.isEmpty && heatFill != .clear {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(heatFill)
                }

                // Sliding Liquid Glass Square Selector
                if isSelected {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Color.white.opacity(colorScheme == .dark ? 0.20 : 0.56))
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.78 : 0.98), lineWidth: 1.8)
                        )
                        .shadow(color: Color.black.opacity(0.16), radius: 6, y: 2)
                        .matchedGeometryEffect(id: "selectedDateGlass", in: glassSelectionNS)
                }

                if let lead = billBadges.first {
                    ZStack {
                        if billBadges.count > 1 {
                            let back = billBadges[1]
                            BrandIconView(
                                brandID: back.brandID,
                                fallbackSymbol: back.sfSymbol ?? "repeat",
                                fallbackHex: back.hex,
                                size: 28,
                                cornerRadius: 8,
                                showBorder: true
                            )
                            .rotationEffect(.degrees(-11))
                            .offset(x: -4, y: -3)
                            .opacity(0.92)
                        }

                        BrandIconView(
                            brandID: lead.brandID,
                            fallbackSymbol: lead.sfSymbol ?? "repeat",
                            fallbackHex: lead.hex,
                            size: 32,
                            cornerRadius: 9,
                            showBorder: true
                        )
                        .shadow(color: .black.opacity(0.12), radius: 3, y: 1.5)

                        if billBadges.count > 1 {
                            Text("\(billBadges.count)")
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(width: 14, height: 14)
                                .background(Circle().fill(Color.black.opacity(0.78)))
                                .offset(x: 13, y: -13)
                        }
                    }
                } else if daySpent > 0 || dayIncome > 0 {
                    VStack(spacing: 1) {
                        Text("\(dayNum)")
                            .font(.system(size: 13.5, weight: (isToday || isSelected) ? .black : .bold, design: .rounded))
                            .foregroundStyle(isToday ? AppTheme.expenseCoral : (colorScheme == .dark ? Color.white.opacity(0.92) : Color.black.opacity(0.84)))
                        Text(daySpent > 0 ? store.compactNumber(daySpent) : "+\(store.compactNumber(dayIncome))")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(daySpent > 0 ? AppTheme.expenseCoral : AppTheme.incomeGreen)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .padding(.horizontal, 2)
                } else {
                    Text("\(dayNum)")
                        .font(.system(size: 15, weight: (isToday || isSelected) ? .black : .semibold, design: .rounded))
                        .foregroundStyle(isToday ? AppTheme.expenseCoral : (colorScheme == .dark ? Color.white.opacity(0.88) : Color.black.opacity(0.76)))
                }
            }
            .frame(width: 44, height: 46)
        }
        .buttonStyle(.plain)
    }

    private func makeMonthGridDates() -> [Date?] {
        let comps = cal.dateComponents([.year, .month], from: displayedMonth)
        guard let firstOfMonth = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: firstOfMonth) else {
            return []
        }
        let firstWeekday = cal.component(.weekday, from: firstOfMonth)
        let leadingBlanks = (firstWeekday + 5) % 7
        var cells: [Date?] = Array(repeating: nil, count: leadingBlanks)
        for day in range {
            if let d = cal.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                cells.append(d)
            }
        }
        return cells
    }
}

// MARK: - Horizontal Torn-Off Ticket Rows (Option A: Equal-Height Refined Micro-Tear Stub!)

struct TornTicketBillRow: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    let bill: RecurringBill

    var body: some View {
        let acc = store.account(for: bill.accountID)
        let m = Calendar.current.component(.month, from: bill.nextDueDate)
        let d = Calendar.current.component(.day, from: bill.nextDueDate)
        let tint = Color(hex: bill.accentHex)

        HStack(spacing: 2) {
            // Left main stub
            HStack(spacing: 12) {
                BrandIconView(brandID: bill.brandID, fallbackSymbol: "repeat", fallbackHex: bill.accentHex, size: 40, cornerRadius: 12)
                VStack(alignment: .leading, spacing: 4) {
                    Text(bill.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Text("\(m)月\(d)日 · 待扣")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        if let acc {
                            HStack(spacing: 3) {
                                BrandIconView(brandID: acc.brandID, fallbackSymbol: "creditcard", fallbackHex: acc.primaryHex, size: 15, cornerRadius: 7.5)
                                Text(acc.name)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(AppTheme.elevatedSurface(colorScheme)))
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity)
            .background(
                SerratedRightEdgeShape(cornerRadius: 18)
                    .fill(AppTheme.cardSurface(colorScheme))
                    .shadow(color: .black.opacity(0.045), radius: 5, y: 2)
            )

            // Right stub: strictly equal height, interlocking serrated edge, subtle +1.6° micro-tear
            VStack(spacing: 2) {
                Text(store.formatAmount(store.toBase(bill.amount, currency: bill.currency)))
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.expenseCoral)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if bill.currency != store.settings.baseCurrency {
                    Text(store.formatAmount(bill.amount, currency: bill.currency))
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                } else {
                    Text(bill.cycle.rawValue)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }
            }
            .padding(.horizontal, 8)
            .frame(width: 112)
            .frame(maxHeight: .infinity)
            .background(
                ZStack {
                    SerratedLeftEdgeShape(cornerRadius: 18)
                        .fill(AppTheme.cardSurface(colorScheme))
                    SerratedLeftEdgeShape(cornerRadius: 18)
                        .fill(tint.opacity(colorScheme == .dark ? 0.22 : 0.12))
                    SerratedLeftEdgeShape(cornerRadius: 18)
                        .stroke(tint.opacity(0.24), lineWidth: 1)
                }
                .shadow(color: tint.opacity(0.11), radius: 6, x: 1, y: 3)
            )
            .rotationEffect(.degrees(1.6), anchor: .topLeading)
            .offset(x: 1, y: 1.5)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct TornTicketTransactionRow: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    let transaction: TransactionRecord

    var body: some View {
        let cat = store.category(for: transaction.categoryID)
        let acc = store.account(for: transaction.accountID)
        let tintHex = transaction.brandID != nil ? BrandCatalog.accentHex(for: transaction.brandID) : cat.colorHex
        let tint = Color(hex: tintHex)
        let isIncome = transaction.kind == .income

        ZStack(alignment: .trailing) {
            HStack(spacing: 2) {
                HStack(spacing: 12) {
                    BrandIconView(brandID: transaction.brandID, fallbackSymbol: cat.sfSymbol, fallbackHex: cat.colorHex, size: 40, cornerRadius: 12)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(transaction.title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AppTheme.primaryInk(colorScheme))
                            .lineLimit(1)
                        HStack(spacing: 6) {
                            Text(store.formattedTimeOnly(transaction.date))
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.secondaryInk(colorScheme))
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
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity)
                .background(
                    SerratedRightEdgeShape(cornerRadius: 18)
                        .fill(AppTheme.cardSurface(colorScheme))
                        .shadow(color: .black.opacity(0.045), radius: 5, y: 2)
                )

                // Right price stub: strictly equal height, subtle +1.6° micro-tear
                VStack(spacing: 2) {
                    let signedBase = isIncome
                        ? store.toBase(transaction.amount, currency: transaction.currency)
                        : -store.toBase(transaction.amount, currency: transaction.currency)
                    Text(store.formatAmount(signedBase, signed: true))
                        .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(isIncome ? AppTheme.incomeGreen : AppTheme.expenseCoral)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if transaction.currency != store.settings.baseCurrency {
                        Text(store.formatAmount(transaction.amount, currency: transaction.currency))
                            .font(.system(size: 11, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    } else {
                        Text(cat.name)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                }
                .padding(.horizontal, 8)
                .frame(width: 112)
                .frame(maxHeight: .infinity)
                .background(
                    ZStack {
                        SerratedLeftEdgeShape(cornerRadius: 18)
                            .fill(AppTheme.cardSurface(colorScheme))
                        SerratedLeftEdgeShape(cornerRadius: 18)
                            .fill(tint.opacity(colorScheme == .dark ? 0.22 : 0.12))
                        SerratedLeftEdgeShape(cornerRadius: 18)
                            .stroke(tint.opacity(0.24), lineWidth: 1)
                    }
                    .shadow(color: tint.opacity(0.11), radius: 6, x: 1, y: 3)
                )
                .rotationEffect(.degrees(1.6), anchor: .topLeading)
                .offset(x: 1, y: 1.5)
            }
            .fixedSize(horizontal: false, vertical: true)

            if transaction.isAutoCharged {
                PaidRubberStampView(date: transaction.date, size: 50)
                    .offset(x: -112, y: 2)
            }
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Year Overview 12-Month Matrix

struct YearCalendarView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State var year: Int
    var onSelectMonth: (Date) -> Void

    private let cal = Calendar.current

    var body: some View {
        let anchor = cal.date(from: DateComponents(year: year, month: 1, day: 1)) ?? Date()
        let yTxs = store.transactions(inYearOf: anchor)
        let ySpent = yTxs.filter { $0.kind == .expense }.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }
        let yIncome = yTxs.filter { $0.kind == .income }.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }
        let yNet = yIncome - ySpent

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Button { year -= 1 } label: { Image(systemName: "chevron.left").padding(6) }
                            Text("\(String(year))年")
                                .font(.system(size: 30, weight: .black, design: .rounded))
                            Button { year += 1 } label: { Image(systemName: "chevron.right").padding(6) }
                        }
                        Text("全年 \(yTxs.count) 笔 · 净收益")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        HStack(alignment: .firstTextBaseline) {
                            SplitAmountText(amount: yNet, integerSize: 28, fractionSize: 17, symbolSize: 18, color: AppTheme.primaryInk(colorScheme))
                            Spacer()
                            Text("收 \(store.formatAmount(yIncome)) · 支 \(store.formatAmount(ySpent))")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                    }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(1...12, id: \.self) { m in
                            let mDate = cal.date(from: DateComponents(year: year, month: m, day: 1)) ?? Date()
                            let mNet = store.monthlyIncome(for: mDate) - store.monthlyExpense(for: mDate)
                            Button {
                                onSelectMonth(mDate)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("\(m)月")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(AppTheme.primaryInk(colorScheme))

                                    let count = cal.range(of: .day, in: .month, for: mDate)?.count ?? 30
                                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 3) {
                                        ForEach(1...count, id: \.self) { d in
                                            let cellDate = cal.date(from: DateComponents(year: year, month: m, day: d)) ?? mDate
                                            let hasTx = yTxs.contains { cal.isDate($0.date, inSameDayAs: cellDate) }
                                            Circle()
                                                .fill(hasTx ? AppTheme.budgetAccent : Color.secondary.opacity(0.22))
                                                .frame(width: 5, height: 5)
                                        }
                                    }

                                    Spacer(minLength: 2)
                                    Text(mNet == 0 ? "¥0" : (mNet < 0 ? "-\(store.compactNumber(abs(mNet)))" : store.compactNumber(mNet)))
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .foregroundStyle(mNet > 0 ? AppTheme.incomeGreen : (mNet < 0 ? AppTheme.expenseCoral : .secondary))
                                }
                                .padding(12)
                                .frame(height: 112, alignment: .topLeading)
                                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(18)
            }
            .background(AppTheme.pageBackground(colorScheme))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("返回") { dismiss() }
                }
            }
        }
    }
}
