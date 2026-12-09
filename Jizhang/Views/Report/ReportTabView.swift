import SwiftUI
import Charts

struct ReportTabView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    @State private var isYearly: Bool = false
    @State private var anchorDate: Date = Date()
    @State private var selectedCategoryID: String? = nil
    @State private var drilldownCategory: CategoryItem? = nil

    @Namespace private var toggleNS
    private let cal = Calendar.current

    private var periodTitle: String {
        let y = cal.component(.year, from: anchorDate)
        let m = cal.component(.month, from: anchorDate)
        if isYearly { return "\(y)年" }
        let curY = cal.component(.year, from: Date())
        return y == curY ? "\(m)月" : "\(y)年\(m)月"
    }

    var body: some View {
        let spent = currentSpent()
        let income = currentIncome()
        let net = income - spent
        let prevSpent = previousPeriodSpent()
        let delta = spent - prevSpent
        let daysElapsed = max(elapsedDaysInPeriod(), 1)
        let dailyAvg = spent / Double(daysElapsed)
        let rem = isYearly ? (amount: 0.0, count: 0) : store.remainingRecurringTotal(inMonthOf: anchorDate)
        let budget = store.budgetMetrics(for: anchorDate)
        let sixMonths = store.sixMonthSeries(endingAt: anchorDate)
        let breakdown = store.categoryBreakdown(for: anchorDate, isYearly: isYearly)
        let merchants = store.merchantRankings(for: anchorDate, isYearly: isYearly)

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                // Header + Liquid Glass 月/年 Segmented Toggle
                HStack {
                    Text("报告")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    Spacer()

                    GlassEffectContainer {
                        HStack(spacing: 4) {
                            periodToggleButton(title: "月", active: !isYearly) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) { isYearly = false }
                            }
                            periodToggleButton(title: "年", active: isYearly) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) { isYearly = true }
                            }
                        }
                        .padding(4)
                        .glassEffect(.regular, in: Capsule())
                    }
                }
                .padding(.top, 10)

                // Period Stepper
                HStack {
                    Button { shiftPeriod(-1) } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            .frame(width: 40, height: 32)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Text(periodTitle)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    Spacer()
                    Button { shiftPeriod(1) } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            .frame(width: 40, height: 32)
                    }
                    .buttonStyle(.plain)
                }

                // 1. Primary Spending Summary Card
                VStack(alignment: .leading, spacing: 12) {
                    Text("\(periodTitle)支出")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))

                    HStack(alignment: .center, spacing: 10) {
                        SplitAmountText(
                            amount: spent,
                            integerSize: 32,
                            fractionSize: 19,
                            symbolSize: 20,
                            color: AppTheme.primaryInk(colorScheme)
                        )
                        Spacer()
                        if prevSpent > 0 {
                            let isUp = delta >= 0
                            HStack(spacing: 4) {
                                Image(systemName: isUp ? "chart.line.uptrend.xyaxis" : "chart.line.downtrend.xyaxis")
                                    .font(.system(size: 11, weight: .bold))
                                Text("\(store.formatAmount(abs(delta))) 较上期")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                            }
                            .foregroundStyle(isUp ? AppTheme.warningOrange : AppTheme.incomeGreen)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill((isUp ? AppTheme.warningOrange : AppTheme.incomeGreen).opacity(0.12))
                            )
                        }
                    }

                    if !isYearly && rem.amount > 0 {
                        Text("还有 \(store.formatAmount(rem.amount)) 周期账单要扣，预计共 \(store.formatAmount(spent + rem.amount))")
                            .font(.system(size: 12.5))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }

                    HStack {
                        metricColumn(title: "收入", value: store.formatAmount(income), color: AppTheme.incomeGreen)
                        Spacer()
                        metricColumn(title: "结余", value: store.formatAmount(net), color: AppTheme.primaryInk(colorScheme))
                        Spacer()
                        metricColumn(title: "日均支出", value: store.formatAmount(dailyAvg), color: AppTheme.primaryInk(colorScheme))
                    }
                    .padding(.top, 4)
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))

                // 2. Budget Card (Monthly)
                if !isYearly {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("预算")
                                .font(.system(size: 15, weight: .bold))
                            Text("\(store.formatAmount(store.settings.monthlyBudget))/月")
                                .font(.system(size: 13, design: .rounded))
                                .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            Spacer()
                            Text("\(Int((budget.ratio * 100).rounded()))%")
                                .font(.system(size: 15, weight: .heavy, design: .rounded))
                                .foregroundStyle(AppTheme.budgetAccent)
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(AppTheme.elevatedSurface(colorScheme))
                                Capsule()
                                    .fill(AppTheme.budgetAccent)
                                    .frame(width: max(8, geo.size.width * CGFloat(budget.ratio)))
                            }
                        }
                        .frame(height: 9)

                        Text("还剩 \(store.formatAmount(budget.remaining)) · 每天可花 \(store.formatAmount(budget.dailyAllowance))")
                            .font(.system(size: 12.5))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                    .padding(18)
                    .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
                }

                // 3. Last 6 Months Grouped Bar Card ("近 6 个月")
                sixMonthChartCard(points: sixMonths)

                // 4. Category Donut Card ("花在哪儿")
                categoryDonutCard(breakdown: breakdown)

                // 5. Merchant Rankings Card ("钱花在哪些地方")
                merchantRankingCard(merchants: merchants)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 120)
        }
        .background(AppTheme.pageBackground(colorScheme))
        .sheet(item: $drilldownCategory) { cat in
            CategoryTransactionsSheet(category: cat, anchorDate: anchorDate, isYearly: isYearly)
        }
    }

    // MARK: - 6-Month Chart

    private func sixMonthChartCard(points: [SixMonthPoint]) -> some View {
        let maxVal = max(points.map { max($0.spent + $0.projected, $0.income) }.max() ?? 1000, 100)

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("近 6 个月")
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                HStack(spacing: 10) {
                    legendDot(color: Color(hex: "#646EE8"), label: "支出")
                    legendDot(color: Color(hex: "#98A4F5"), label: "预计", hatched: true)
                    legendDot(color: Color(hex: "#3FB96B"), label: "收入")
                }
            }

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(points) { pt in
                    let totalExp = pt.spent + pt.projected
                    let expH = max(totalExp > 0 ? 12 : 0, 130 * CGFloat(totalExp / maxVal))
                    let spentH = totalExp > 0 ? expH * CGFloat(pt.spent / totalExp) : 0
                    let incH = max(pt.income > 0 ? 12 : 0, 130 * CGFloat(pt.income / maxVal))

                    VStack(spacing: 6) {
                        Text(totalExp > 0 ? store.compactNumber(totalExp) : "")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        HStack(alignment: .bottom, spacing: 4) {
                            // Expense + Projected stacked capsule
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(AppTheme.elevatedSurface(colorScheme))
                                    .frame(width: 24, height: 130)

                                if totalExp > 0 {
                                    VStack(spacing: 0) {
                                        if pt.projected > 0 {
                                            Rectangle()
                                                .fill(Color(hex: "#7F8BF5").opacity(0.32))
                                                .overlay { DiagonalHatchView(color: Color(hex: "#5865D8"), lineWidth: 2, spacing: 5) }
                                                .frame(height: max(expH - spentH, 0))
                                        }
                                        Rectangle()
                                            .fill(pt.isCurrentMonth ? Color(hex: "#5865D8") : Color(hex: "#9EA4EE"))
                                            .frame(height: spentH)
                                    }
                                    .frame(width: 24, height: expH)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }
                            }

                            // Income thin green bar
                            Capsule()
                                .fill(pt.isCurrentMonth ? Color(hex: "#2EAA5E") : Color(hex: "#86D8A4"))
                                .frame(width: 7, height: incH)
                        }

                        Text(pt.label)
                            .font(.system(size: 12, weight: pt.isCurrentMonth ? .bold : .medium))
                            .foregroundStyle(pt.isCurrentMonth ? AppTheme.primaryInk(colorScheme) : AppTheme.secondaryInk(colorScheme))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
    }

    // MARK: - Category Donut Chart

    private func categoryDonutCard(breakdown: [CategoryBreakdownPoint]) -> some View {
        let activeItem = breakdown.first(where: { $0.id == selectedCategoryID }) ?? breakdown.first

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("花在哪儿")
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                Text("点分类看明细")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
            }

            if breakdown.isEmpty {
                Text("本期还没有支出记录")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
            } else {
                HStack(spacing: 16) {
                    ZStack {
                        Chart(breakdown) { item in
                            SectorMark(
                                angle: .value("金额", item.amount),
                                innerRadius: .ratio(0.62),
                                angularInset: 2
                            )
                            .foregroundStyle(Color(hex: item.category.colorHex))
                            .cornerRadius(4)
                        }
                        .frame(width: 138, height: 138)

                        if let active = activeItem {
                            VStack(spacing: 2) {
                                Text("\(Int((active.percentage * 100).rounded()))%")
                                    .font(.system(size: 22, weight: .black, design: .rounded))
                                    .monospacedDigit()
                                Text(active.category.name)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(breakdown.prefix(7)) { item in
                            Button {
                                selectedCategoryID = item.id
                                drilldownCategory = item.category
                            } label: {
                                HStack(spacing: 7) {
                                    Circle()
                                        .fill(Color(hex: item.category.colorHex))
                                        .frame(width: 8, height: 8)
                                    Text(item.category.name)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                    Spacer()
                                    Text(store.formatAmount(item.amount))
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        if breakdown.count > 7 {
                            Text("还有 \(breakdown.count - 7) 个分类")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
    }

    // MARK: - Merchant Rankings

    private func merchantRankingCard(merchants: [MerchantRankingItem]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("钱花在哪些地方")
                .font(.system(size: 16, weight: .bold))

            if merchants.isEmpty {
                Text("暂无商户消费记录")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
            } else {
                VStack(spacing: 14) {
                    ForEach(merchants) { m in
                        HStack(spacing: 12) {
                            BrandIconView(brandID: m.brandID, fallbackSymbol: "storefront.fill", fallbackHex: m.accentHex, size: 40, cornerRadius: 11)
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(m.name)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                    Spacer()
                                    Text("\(m.count) 次")
                                        .font(.system(size: 12))
                                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                                    Text(store.formatAmount(m.amount))
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                }

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(AppTheme.elevatedSurface(colorScheme))
                                        Capsule()
                                            .fill(Color(hex: m.accentHex))
                                            .frame(width: max(8, geo.size.width * CGFloat(m.shareOfTop)))
                                    }
                                }
                                .frame(height: 5.5)
                            }
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
    }

    // MARK: - Helpers

    private func periodToggleButton(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(active ? AppTheme.primaryInk(colorScheme) : AppTheme.secondaryInk(colorScheme))
                .frame(width: 46, height: 34)
                .background {
                    if active {
                        Capsule()
                            .fill(AppTheme.cardSurface(colorScheme))
                            .matchedGeometryEffect(id: "repToggle", in: toggleNS)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private func metricColumn(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 12)).foregroundStyle(AppTheme.secondaryInk(colorScheme))
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
        }
    }

    private func legendDot(color: Color, label: String, hatched: Bool = false) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3)
                .fill(hatched ? color.opacity(0.45) : color)
                .frame(width: 9, height: 9)
            Text(label).font(.system(size: 11)).foregroundStyle(AppTheme.secondaryInk(colorScheme))
        }
    }

    private func shiftPeriod(_ delta: Int) {
        let comp: Calendar.Component = isYearly ? .year : .month
        if let next = cal.date(byAdding: comp, value: delta, to: anchorDate) {
            withAnimation(.snappy(duration: 0.25)) { anchorDate = next }
            store.hapticSelection()
        }
    }

    private func currentSpent() -> Double {
        let txs = isYearly ? store.transactions(inYearOf: anchorDate) : store.transactions(inMonthOf: anchorDate)
        return txs.filter { $0.kind == .expense }.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }
    }

    private func currentIncome() -> Double {
        let txs = isYearly ? store.transactions(inYearOf: anchorDate) : store.transactions(inMonthOf: anchorDate)
        return txs.filter { $0.kind == .income }.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }
    }

    private func previousPeriodSpent() -> Double {
        let comp: Calendar.Component = isYearly ? .year : .month
        guard let prev = cal.date(byAdding: comp, value: -1, to: anchorDate) else { return 0 }
        let txs = isYearly ? store.transactions(inYearOf: prev) : store.transactions(inMonthOf: prev)
        return txs.filter { $0.kind == .expense }.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }
    }

    private func elapsedDaysInPeriod() -> Int {
        if isYearly {
            if cal.isDate(anchorDate, equalTo: Date(), toGranularity: .year) {
                return cal.ordinality(of: .day, in: .year, for: Date()) ?? 1
            }
            return 365
        } else {
            if cal.isDate(anchorDate, equalTo: Date(), toGranularity: .month) {
                return cal.component(.day, from: Date())
            }
            return cal.range(of: .day, in: .month, for: anchorDate)?.count ?? 30
        }
    }
}

struct CategoryTransactionsSheet: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let category: CategoryItem
    let anchorDate: Date
    let isYearly: Bool

    @State private var editingTransaction: TransactionRecord? = nil

    var body: some View {
        let source = isYearly ? store.transactions(inYearOf: anchorDate) : store.transactions(inMonthOf: anchorDate)
        let items = source.filter { $0.categoryID == category.id && $0.kind == .expense }

        NavigationStack {
            List {
                ForEach(items) { tx in
                    Button {
                        editingTransaction = tx
                    } label: {
                        HStack(spacing: 12) {
                            BrandIconView(brandID: tx.brandID, fallbackSymbol: category.sfSymbol, fallbackHex: category.colorHex, size: 36, cornerRadius: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tx.title).font(.headline).foregroundStyle(.primary)
                                Text(store.formattedDateTime(tx.date)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(store.formatAmount(-tx.amount, currency: tx.currency, signed: true))
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.expenseCoral)
                        }
                    }
                }
            }
            .navigationTitle("\(category.name)明细 (\(items.count) 笔)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(item: $editingTransaction) { tx in
                TransactionEditorSheet(transaction: tx)
            }
        }
    }
}
