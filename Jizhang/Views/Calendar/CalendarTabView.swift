import SwiftUI

struct CalendarTabView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var onOpenAdd: () -> Void

    @State private var displayedMonth: Date = Date()
    @State private var selectedDay: Date = Calendar.current.startOfDay(for: Date())
    @State private var showYearView: Bool = false
    @State private var selectedBillForDetail: RecurringBill? = nil

    private let cal = Calendar.current

    private var monthNumber: Int { cal.component(.month, from: displayedMonth) }
    private var yearNumber: Int { cal.component(.year, from: displayedMonth) }
    private var isCurrentYear: Bool { yearNumber == cal.component(.year, from: Date()) }

    private var monthTitle: String {
        isCurrentYear ? "\(monthNumber)月" : "\(yearNumber)年\(monthNumber)月"
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Atmospheric slate backdrop matching video 00:46
            LinearGradient(
                stops: [
                    .init(color: colorScheme == .dark ? Color(hex: "#1D2026") : Color(hex: "#4B505B"), location: 0.0),
                    .init(color: colorScheme == .dark ? Color(hex: "#14161B") : Color(hex: "#7E848F"), location: 0.28),
                    .init(color: AppTheme.pageBackground(colorScheme), location: 0.54),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Oversized faint month watermark behind header
            Text("\(monthNumber)")
                .font(.system(size: 168, weight: .black, design: .rounded))
                .foregroundStyle(.white.opacity(colorScheme == .dark ? 0.05 : 0.12))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 18)
                .offset(y: 44)
                .allowsHitTesting(false)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Header
                    calendarHeader

                    // Water-Caustics Liquid Glass Calendar Grid
                    WaterCausticsCalendarCard(
                        displayedMonth: displayedMonth,
                        selectedDay: $selectedDay
                    )
                    .padding(.horizontal, 16)

                    // Selected Day Header + Torn Ticket Rows
                    selectedDaySection
                        .padding(.horizontal, 18)

                    // Full Month Ledger Summary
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
    }

    // MARK: - Header

    private var calendarHeader: some View {
        let mSpent = store.monthlyExpense(for: displayedMonth)
        let mIncome = store.monthlyIncome(for: displayedMonth)
        let mCount = store.monthlyTransactionCount(for: displayedMonth)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 12) {
                    Button {
                        shiftMonth(-1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)

                    Text(monthTitle)
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())

                    Button {
                        shiftMonth(1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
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
                Text("\(mCount) 笔 · 支出")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.76))

                HStack(alignment: .firstTextBaseline) {
                    SplitAmountText(
                        amount: mSpent,
                        integerSize: 32,
                        fractionSize: 19,
                        symbolSize: 21,
                        color: .white
                    )
                    Spacer()
                    Text("收入 \(store.formatAmount(mIncome))")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.86))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    // MARK: - Selected Day Details (Torn Ticket Stub Rows)

    private var selectedDaySection: some View {
        let dayTxs = store.transactions.filter { cal.isDate($0.date, inSameDayAs: selectedDay) }
        let dayBills = billsOccurring(on: selectedDay)
        let daySpent = dayTxs.filter { $0.kind == .expense }.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(store.formattedShortDateWeekday(selectedDay) + (cal.isDateInToday(selectedDay) ? " · 今天" : ""))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                Spacer()
                if daySpent > 0 {
                    Text(store.formatAmount(daySpent))
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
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
                VStack(spacing: 10) {
                    ForEach(dayBills) { bill in
                        Button {
                            selectedBillForDetail = bill
                        } label: {
                            TornTicketBillRow(bill: bill)
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(dayTxs) { tx in
                        TornTicketTransactionRow(transaction: tx)
                            .contextMenu {
                                Button("删除这笔记录", role: .destructive) {
                                    store.deleteTransaction(tx.id)
                                }
                            }
                    }
                }
            }
        }
    }

    // MARK: - Monthly Ledger Section

    private var monthlyLedgerSection: some View {
        let monthTxs = store.transactions(inMonthOf: displayedMonth)
        let net = store.monthlyIncome(for: displayedMonth) - store.monthlyExpense(for: displayedMonth)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(monthTitle)流水")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                Spacer()
                Text("\(monthTxs.count) 笔 · 结余 \(store.formatAmount(net))")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
            }

            if !monthTxs.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(monthTxs.prefix(12).enumerated()), id: \.element.id) { idx, tx in
                        let cat = store.category(for: tx.categoryID)
                        HStack(spacing: 12) {
                            BrandIconView(brandID: tx.brandID, fallbackSymbol: cat.sfSymbol, fallbackHex: cat.colorHex, size: 36, cornerRadius: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tx.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(AppTheme.primaryInk(colorScheme))
                                Text(formattedMonthDayTime(tx.date)).font(.system(size: 11)).foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            }
                            Spacer()
                            let signed = tx.kind == .income ? tx.amount : -tx.amount
                            Text(store.formatAmount(signed, currency: tx.currency, signed: true))
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(tx.kind == .income ? AppTheme.incomeGreen : AppTheme.primaryInk(colorScheme))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        if idx < min(monthTxs.count, 12) - 1 {
                            Divider().padding(.leading, 60)
                        }
                    }
                }
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
            }
        }
    }

    // MARK: - Helpers

    private func formattedMonthDayTime(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "M月d日 HH:mm"
        return df.string(from: date)
    }

    private func shiftMonth(_ delta: Int) {
        if let next = cal.date(byAdding: .month, value: delta, to: displayedMonth) {
            withAnimation(.snappy(duration: 0.25)) {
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

// MARK: - Water-Caustics Liquid Glass Calendar Grid

struct WaterCausticsCalendarCard: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    let displayedMonth: Date
    @Binding var selectedDay: Date

    private let cal = Calendar.current
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    var body: some View {
        let days = makeMonthGridDates()

        ZStack {
            // Metal Water-Caustics Liquid Glass Board
            TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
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
                // Weekday header
                HStack {
                    ForEach(weekdays, id: \.self) { w in
                        Text(w)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.65) : Color.black.opacity(0.5))
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 14)

                // Days Grid
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 7), spacing: 8) {
                    ForEach(Array(days.enumerated()), id: \.offset) { _, maybeDate in
                        if let date = maybeDate {
                            dayCell(date)
                        } else {
                            Color.clear.frame(height: 46)
                        }
                    }
                }
                .padding(.bottom, 14)
            }
            .padding(.horizontal, 12)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.22 : 0.88), lineWidth: 2)
        )
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.10), radius: 16, y: 8)
    }

    private func dayCell(_ date: Date) -> some View {
        let dayNum = cal.component(.day, from: date)
        let isSelected = cal.isDate(date, inSameDayAs: selectedDay)
        let isToday = cal.isDateInToday(date)

        let billOnDay = store.activeRecurringBills.first { bill in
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

        let spent = store.transactions
            .filter { $0.kind == .expense && cal.isDate($0.date, inSameDayAs: date) }
            .reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }

        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                selectedDay = cal.startOfDay(for: date)
            }
            store.hapticSelection()
        } label: {
            VStack(spacing: 3) {
                if let billOnDay {
                    BrandIconView(
                        brandID: billOnDay.brandID,
                        fallbackSymbol: "repeat",
                        fallbackHex: billOnDay.accentHex,
                        size: 36,
                        cornerRadius: 10,
                        showBorder: true
                    )
                    .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                } else if spent > 0 {
                    VStack(spacing: 1) {
                        Text("\(dayNum)")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(isToday ? Color(hex: "#D93829") : AppTheme.primaryInk(colorScheme))
                        Text(store.compactNumber(spent))
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            .lineLimit(1)
                    }
                    .frame(width: 38, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(colorScheme == .dark ? Color.white.opacity(0.12) : Color.white.opacity(0.84))
                    )
                } else {
                    Text("\(dayNum)")
                        .font(.system(size: 15, weight: isToday ? .black : .medium, design: .rounded))
                        .foregroundStyle(isToday ? Color(hex: "#D93829") : (colorScheme == .dark ? Color.white.opacity(0.82) : Color.black.opacity(0.68)))
                        .frame(width: 38, height: 36)
                }

                // Signature Red Underline on Selected Day
                Capsule()
                    .fill(isSelected ? Color(hex: "#E53935") : Color.clear)
                    .frame(width: 22, height: 3.5)
            }
            .frame(height: 46)
        }
        .buttonStyle(.plain)
    }

    private func makeMonthGridDates() -> [Date?] {
        let comps = cal.dateComponents([.year, .month], from: displayedMonth)
        guard let firstOfMonth = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: firstOfMonth) else {
            return []
        }
        let firstWeekday = cal.component(.weekday, from: firstOfMonth) // 1=Sun, 2=Mon
        let leadingBlanks = (firstWeekday + 5) % 7 // Monday = 0
        var cells: [Date?] = Array(repeating: nil, count: leadingBlanks)
        for day in range {
            if let d = cal.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                cells.append(d)
            }
        }
        return cells
    }
}

// MARK: - Horizontal Torn-Off Ticket Rows

struct TornTicketBillRow: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    let bill: RecurringBill

    var body: some View {
        let acc = store.account(for: bill.accountID)
        let m = Calendar.current.component(.month, from: bill.nextDueDate)
        let d = Calendar.current.component(.day, from: bill.nextDueDate)

        HStack(spacing: 3) {
            // Left main stub
            HStack(spacing: 12) {
                BrandIconView(brandID: bill.brandID, fallbackSymbol: "repeat", fallbackHex: bill.accentHex, size: 42, cornerRadius: 12)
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
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(
                SerratedRightEdgeShape(cornerRadius: 18)
                    .fill(AppTheme.cardSurface(colorScheme))
                    .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
            )

            // Right torn-off price stub (slightly angled like video 00:46!)
            VStack(spacing: 2) {
                Text(store.formatAmount(store.toBase(bill.amount, currency: bill.currency)))
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                if bill.currency != store.settings.baseCurrency {
                    Text(store.formatAmount(bill.amount, currency: bill.currency))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }
            }
            .frame(width: 108)
            .frame(maxHeight: .infinity)
            .background(
                SerratedLeftEdgeShape(cornerRadius: 18)
                    .fill(colorScheme == .dark ? Color(hex: "#212735") : Color(hex: "#EEF4FB"))
                    .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
            )
            .rotationEffect(.degrees(1.6))
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct TornTicketTransactionRow: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    let transaction: TransactionRecord

    private func formattedHourMinute(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        return df.string(from: date)
    }

    var body: some View {
        let cat = store.category(for: transaction.categoryID)
        let acc = store.account(for: transaction.accountID)

        ZStack(alignment: .trailing) {
            HStack(spacing: 3) {
                HStack(spacing: 12) {
                    BrandIconView(brandID: transaction.brandID, fallbackSymbol: cat.sfSymbol, fallbackHex: cat.colorHex, size: 40, cornerRadius: 12)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(transaction.title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AppTheme.primaryInk(colorScheme))
                            .lineLimit(1)
                        HStack(spacing: 6) {
                            Text(formattedHourMinute(transaction.date))
                                .font(.system(size: 12))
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
                        .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
                )

                VStack(spacing: 2) {
                    let signedBase = transaction.kind == .income
                        ? store.toBase(transaction.amount, currency: transaction.currency)
                        : -store.toBase(transaction.amount, currency: transaction.currency)
                    Text(store.formatAmount(signedBase, signed: true))
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(transaction.kind == .income ? AppTheme.incomeGreen : AppTheme.primaryInk(colorScheme))
                    if transaction.currency != store.settings.baseCurrency {
                        Text(store.formatAmount(transaction.amount, currency: transaction.currency))
                            .font(.system(size: 11, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    } else {
                        Text(cat.name)
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                }
                .frame(width: 104)
                .frame(maxHeight: .infinity)
                .background(
                    SerratedLeftEdgeShape(cornerRadius: 18)
                        .fill(AppTheme.cardSurface(colorScheme))
                        .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
                )
            }
            .fixedSize(horizontal: false, vertical: true)

            if transaction.isAutoCharged {
                PaidRubberStampView(date: transaction.date, size: 52)
                    .offset(x: -102, y: 2)
            }
        }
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
                        Text("全年 \(yTxs.count) 笔 · 支出")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        HStack(alignment: .firstTextBaseline) {
                            SplitAmountText(amount: ySpent, integerSize: 28, fractionSize: 17, symbolSize: 18, color: AppTheme.primaryInk(colorScheme))
                            Spacer()
                            Text("收入 \(store.formatAmount(yIncome))")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                    }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(1...12, id: \.self) { m in
                            let mDate = cal.date(from: DateComponents(year: year, month: m, day: 1)) ?? Date()
                            let mSpent = store.monthlyExpense(for: mDate)
                            Button {
                                onSelectMonth(mDate)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("\(m)月")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(AppTheme.primaryInk(colorScheme))

                                    // Mini 5x7 matrix dots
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
                                    Text(mSpent > 0 ? store.compactNumber(mSpent) : "¥0")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .foregroundStyle(mSpent > 0 ? AppTheme.primaryInk(colorScheme) : .secondary)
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
