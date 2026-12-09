import SwiftUI
import Charts

struct WalletTabView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var onOpenAddForAccount: (UUID, TransactionKind) -> Void

    @State private var displayCurrency: CurrencyCode = .cny
    @State private var expandedAccountID: UUID? = nil
    @State private var showAccountEditor: Bool = false
    @State private var editingAccount: Account? = nil
    @State private var adjustingAccount: Account? = nil
    @State private var editingTransaction: TransactionRecord? = nil

    private var expandedAccount: Account? {
        guard let id = expandedAccountID else { return nil }
        return store.accounts.first { $0.id == id }
    }

    var body: some View {
        let nw = store.netWorth(in: displayCurrency)
        let shortfall = store.allAccountShortfalls()

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                // Tight Compact Top Header + Net Worth (Notion #11: minimal top gap, cards flow top-down!)
                HStack(alignment: .center) {
                    Text("钱包")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))

                    Spacer()

                    GlassEffectContainer(spacing: 10) {
                        Button {
                            store.hapticImpact(.light)
                            editingAccount = nil
                            showAccountEditor = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                .frame(width: 42, height: 42)
                        }
                        .glassEffect(.regular.interactive(), in: Circle())
                    }
                }
                .padding(.top, 2)

                // Compact Net Worth Bar
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center) {
                        Button { store.togglePrivacyMask() } label: {
                            HStack(spacing: 6) {
                                SplitAmountText(
                                    amount: nw,
                                    currency: displayCurrency,
                                    integerSize: 30,
                                    fractionSize: 18,
                                    symbolSize: 20,
                                    color: AppTheme.primaryInk(colorScheme)
                                )
                                Image(systemName: store.settings.hideAllAmounts ? "eye.slash" : "eye")
                                    .font(.system(size: 13))
                                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            }
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Menu {
                            ForEach(CurrencyCode.fiatCases) { cur in
                                Button("按\(cur.chineseName)算 (\(cur.symbol.trimmingCharacters(in: .whitespaces)))") {
                                    displayCurrency = cur
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text("按\(displayCurrency.chineseName)算")
                                    .font(.system(size: 12, weight: .semibold))
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .foregroundStyle(AppTheme.primaryInk(colorScheme))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(AppTheme.elevatedSurface(colorScheme)))
                        }
                    }

                    if store.accounts.isEmpty {
                        Text("净资产 · 0 个账户")
                            .font(.system(size: 12.5))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    } else {
                        HStack(spacing: 4) {
                            Text("净资产 · \(store.accounts.count) 个账户")
                            if shortfall.shortAccounts.count > 0 {
                                Text("· \(shortfall.shortAccounts.count) 张不足 · 缺口")
                                Text(store.formatAmount(shortfall.totalGapBase))
                                    .fontWeight(.bold)
                                    .foregroundStyle(AppTheme.warningOrange)
                            } else {
                                Text("· 余额充足")
                                    .foregroundStyle(AppTheme.incomeGreen)
                            }
                        }
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                }

                // Body: Empty State OR Single Continuous Smoothly-Animating Wallet Card Deck!
                if store.accounts.isEmpty {
                    emptyWalletView
                        .padding(.top, 6)
                } else {
                    smoothWalletCardStage

                    if let active = expandedAccount {
                        expandedAccountDetails(active)
                            .transition(.asymmetric(
                                insertion: .move(edge: .bottom).combined(with: .opacity),
                                removal: .opacity
                            ))
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 120)
        }
        .background(AppTheme.pageBackground(colorScheme))
        .onAppear {
            displayCurrency = store.settings.baseCurrency
        }
        .sheet(isPresented: $showAccountEditor) {
            AccountEditorSheet(existing: editingAccount)
        }
        .sheet(item: $adjustingAccount) { acc in
            AdjustBalanceSheet(account: acc)
        }
        .sheet(item: $editingTransaction) { tx in
            TransactionEditorSheet(transaction: tx)
        }
    }

    // MARK: - Silky Single-Tree Continuous Apple Wallet Card Stage (Notion #11: NO peel film, silky spring glide!)

    private var smoothWalletCardStage: some View {
        let accounts = store.accounts
        let fullCardHeight: CGFloat = 188
        let cascadeStep: CGFloat = 64
        let isAnyExpanded = expandedAccountID != nil
        let otherCards = accounts.filter { $0.id != expandedAccountID }
        let tuckedCount = min(otherCards.count, 4)

        let stageHeight: CGFloat = {
            if isAnyExpanded {
                let miniDeckHeight: CGFloat = tuckedCount > 0 ? (CGFloat(tuckedCount - 1) * 11 + 58 + 14) : 0
                return fullCardHeight + miniDeckHeight
            } else {
                return CGFloat(max(accounts.count - 1, 0)) * cascadeStep + fullCardHeight
            }
        }()

        return ZStack(alignment: .top) {
            ForEach(Array(accounts.enumerated()), id: \.element.id) { idx, acc in
                let isSelected = acc.id == expandedAccountID
                let otherPosition = otherCards.firstIndex(where: { $0.id == acc.id }) ?? 0

                let targetY: CGFloat = {
                    if !isAnyExpanded {
                        return CGFloat(idx) * cascadeStep
                    } else if isSelected {
                        return 0
                    } else {
                        let clampedPos = min(otherPosition, 3)
                        return fullCardHeight + 14 + CGFloat(clampedPos) * 11
                    }
                }()

                let targetScale: CGFloat = {
                    if !isAnyExpanded || isSelected { return 1.0 }
                    let depth = max(0, tuckedCount - 1 - min(otherPosition, 3))
                    return max(0.88, 1.0 - CGFloat(depth) * 0.028)
                }()

                let targetOpacity: Double = {
                    if !isAnyExpanded || isSelected { return 1.0 }
                    return otherPosition < 4 ? 1.0 : 0.0
                }()

                let targetZ: Double = {
                    if !isAnyExpanded { return Double(idx) }
                    if isSelected { return 100.0 }
                    return Double(10 + otherPosition)
                }()

                let targetHeight: CGFloat = (!isAnyExpanded || isSelected) ? fullCardHeight : 58

                WalletCardSurface(
                    account: acc,
                    shortfall: store.forecast(for: acc),
                    isCompactTucked: isAnyExpanded && !isSelected,
                    isExpandedFocus: isSelected
                )
                .frame(height: targetHeight)
                .scaleEffect(targetScale, anchor: .top)
                .offset(y: targetY)
                .opacity(targetOpacity)
                .zIndex(targetZ)
                .onTapGesture {
                    store.hapticImpact(.medium)
                    withAnimation(.interpolatingSpring(mass: 0.9, stiffness: 245, damping: 25)) {
                        if isSelected {
                            expandedAccountID = nil
                        } else {
                            expandedAccountID = acc.id
                        }
                    }
                }
            }
        }
        .frame(height: stageHeight)
        .animation(.interpolatingSpring(mass: 0.9, stiffness: 245, damping: 25), value: expandedAccountID)
    }

    // MARK: - Expanded Account Details

    private func expandedAccountDetails(_ acc: Account) -> some View {
        let info = store.forecast(for: acc)
        let accTxs = store.transactions.filter { $0.accountID == acc.id || $0.toAccountID == acc.id }
        let monthTxs = accTxs.filter { Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month) }
        let mOut = monthTxs.filter { $0.kind == .expense || ($0.kind == .transfer && $0.accountID == acc.id) }
            .reduce(0) { $0 + store.convert($1.amount, from: $1.currency, to: acc.currency) }
        let mIn = monthTxs.filter { $0.kind == .income || ($0.kind == .transfer && $0.toAccountID == acc.id) }
            .reduce(0) { $0 + store.convert($1.amount, from: $1.currency, to: acc.currency) }
        let monthNum = Calendar.current.component(.month, from: Date())

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                walletActionTile(icon: "plus", label: "记一笔") {
                    onOpenAddForAccount(acc.id, .expense)
                }
                walletActionTile(icon: "arrow.left.arrow.right", label: "转账") {
                    onOpenAddForAccount(acc.id, .transfer)
                }
                walletActionTile(icon: "dollarsign.circle", label: "调余额") {
                    adjustingAccount = acc
                }
                walletActionTile(icon: "square.and.pencil", label: "编辑") {
                    editingAccount = acc
                    showAccountEditor = true
                }
            }

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(monthNum)月支出").font(.system(size: 12)).foregroundStyle(.secondary)
                    Text(store.formatAmount(mOut, currency: acc.currency))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.expenseCoral)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(monthNum)月收入").font(.system(size: 12)).foregroundStyle(.secondary)
                    Text(store.formatAmount(mIn, currency: acc.currency))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.incomeGreen)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Text("流水").font(.system(size: 12)).foregroundStyle(.secondary)
                    Text("\(accTxs.count) 笔")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))

            BalanceForecastCard(account: acc, info: info)

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("最近流水").font(.system(size: 15, weight: .bold))
                    Spacer()
                    Text("\(accTxs.count) 笔").font(.system(size: 13)).foregroundStyle(.secondary)
                }

                if accTxs.isEmpty {
                    Text("这个账户还没有流水记录")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 22)
                        .background(RoundedRectangle(cornerRadius: 18).fill(AppTheme.cardSurface(colorScheme)))
                } else {
                    VStack(spacing: 12) {
                        ForEach(accTxs.prefix(10)) { tx in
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
        }
    }

    // MARK: - Empty Wallet Onboarding

    private var emptyWalletView: some View {
        VStack(spacing: 14) {
            Button {
                editingAccount = nil
                showAccountEditor = true
            } label: {
                VStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(AppTheme.elevatedSurface(colorScheme)))
                    Text("添加第一个账户")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    Text("储蓄卡、信用卡、支付宝、微信、Apple Store 区域...")
                        .font(.system(size: 12.5))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .padding(.horizontal, 20)
                .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
            }
            .buttonStyle(.plain)

            Button {
                editingAccount = Account(name: "花呗 / 欠款", kind: .debt, currency: .cny, balance: 0, primaryHex: "#5D5E66", secondaryHex: "#35363B", countsTowardNetWorth: true)
                showAccountEditor = true
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("有没还完的欠款?")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(AppTheme.primaryInk(colorScheme))
                        Text("信用卡、花呗、贷款、借朋友的钱……记下来，一笔笔还清")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                    Spacer()
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
            }
            .buttonStyle(.plain)

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
                Text("点一张卡平滑展开看这个账户的流水与余额推演，也可以直接记一笔或转账。余额会跟着记账自动变动，和实际对不上时用「调余额」改一下。")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    .lineSpacing(3)
            }
            .padding(.top, 4)
        }
    }

    private func walletActionTile(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                Text(label)
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(AppTheme.primaryInk(colorScheme))
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Metallic Apple Wallet Card Surface (Peel Film Removed per Notion #11!)

struct WalletCardSurface: View {
    @Environment(LedgerStore.self) private var store
    let account: Account
    let shortfall: AccountShortfallInfo
    let isCompactTucked: Bool
    var isExpandedFocus: Bool = false

    var body: some View {
        let fg: Color = account.isLightCardText ? .white : Color(hex: "#18181B")
        let subFg: Color = account.isLightCardText ? .white.opacity(0.82) : Color(hex: "#52525B")

        ZStack {
            LinearGradient(
                colors: [Color(hex: account.primaryHex), Color(hex: account.secondaryHex)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.15),
                    .init(color: .white.opacity(0.16), location: 0.44),
                    .init(color: .white.opacity(0.05), location: 0.56),
                    .init(color: .clear, location: 0.82),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 0) {
                // Header Strip: Collapsed/Stacked cards show balance immediately on the right!
                HStack(spacing: 11) {
                    BrandIconView(
                        brandID: account.brandID,
                        fallbackSymbol: "creditcard.fill",
                        fallbackHex: account.secondaryHex,
                        size: isCompactTucked ? 28 : 34,
                        cornerRadius: isCompactTucked ? 14 : 17,
                        showBorder: true
                    )

                    VStack(alignment: .leading, spacing: 1) {
                        Text(account.name)
                            .font(.system(size: isCompactTucked ? 14.5 : 16.5, weight: .bold))
                            .foregroundStyle(fg)
                            .lineLimit(1)
                        if !isExpandedFocus {
                            Text(account.subtitleDisplay)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(subFg)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 6)

                    if isExpandedFocus {
                        Text(account.subtitleDisplay)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(subFg)
                    } else {
                        SplitAmountText(
                            amount: account.balance,
                            currency: account.currency,
                            integerSize: isCompactTucked ? 15.5 : 18.5,
                            fractionSize: isCompactTucked ? 11 : 12.5,
                            symbolSize: isCompactTucked ? 12 : 13.5,
                            color: fg
                        )
                    }
                }

                if !isCompactTucked {
                    Spacer()

                    VStack(alignment: .leading, spacing: 4) {
                        Text(account.kind == .credit ? "当前待还" : "余额")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(subFg)
                        HStack(alignment: .firstTextBaseline) {
                            SplitAmountText(
                                amount: account.balance,
                                currency: account.currency,
                                integerSize: 30,
                                fractionSize: 18,
                                symbolSize: 20,
                                color: fg
                            )
                            Spacer()
                            if account.currency != store.settings.baseCurrency {
                                Text("≈ \(store.formatAmount(store.toBase(account.balance, currency: account.currency)))")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundStyle(subFg)
                            }
                        }
                    }

                    Spacer().frame(height: 12)

                    HStack {
                        if shortfall.isShort, let d = shortfall.firstShortfallDate {
                            let m = Calendar.current.component(.month, from: d)
                            let day = Calendar.current.component(.day, from: d)
                            HStack(spacing: 4) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 11))
                                Text("\(m)月\(day)日不足 · 差 \(store.formatAmount(shortfall.shortfallAmountInAccountCurrency, currency: account.currency))")
                                    .font(.system(size: 11.5, weight: .bold))
                            }
                            .foregroundStyle(AppTheme.warningOrange)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.white.opacity(0.92)))
                        } else {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark.circle")
                                    .font(.system(size: 11))
                                Text("账单够扣到下月底")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .foregroundStyle(fg)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(fg.opacity(0.16)))
                        }

                        Spacer()

                        if let nextD = shortfall.nextBillDate, let nextName = shortfall.nextBillName {
                            let m = Calendar.current.component(.month, from: nextD)
                            let day = Calendar.current.component(.day, from: nextD)
                            Text("下一笔 \(m)月\(day)日 · \(nextName)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(subFg)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, isCompactTucked ? 14 : 18)
        }
        .clipShape(RoundedRectangle(cornerRadius: isCompactTucked ? 20 : 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: isCompactTucked ? 20 : 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.55), lineWidth: 1.2)
        )
        .shadow(color: .black.opacity(0.14), radius: 12, y: 6)
    }
}

// MARK: - Balance Forecast Step Chart

struct BalanceForecastCard: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    let account: Account
    let info: AccountShortfallInfo

    var body: some View {
        let endDate = info.forecastPoints.last?.date ?? Date()
        let endM = Calendar.current.component(.month, from: endDate)
        let endD = Calendar.current.component(.day, from: endDate)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("余额推演")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                Text("到 \(endM)月\(endD)日")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            if info.isShort, let d = info.firstShortfallDate, let billName = info.firstShortfallBillName {
                let m = Calendar.current.component(.month, from: d)
                let day = Calendar.current.component(.day, from: d)
                Text("\(m)月\(day)日扣 \(billName) 时不够，到月底还差 \(store.formatAmount(info.shortfallAmountInAccountCurrency, currency: account.currency))")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(AppTheme.warningOrange)
            } else {
                Text("未来 55 天预计扣款均在当前余额承受范围内")
                    .font(.system(size: 12.5))
                    .foregroundStyle(AppTheme.incomeGreen)
            }

            Chart {
                RuleMark(y: .value("零线", 0))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(Color.secondary.opacity(0.45))

                ForEach(info.forecastPoints) { pt in
                    AreaMark(
                        x: .value("日期", pt.date),
                        yStart: .value("零", 0),
                        yEnd: .value("余额", pt.balance)
                    )
                    .interpolationMethod(.stepEnd)
                    .foregroundStyle(
                        pt.balance >= 0
                        ? LinearGradient(colors: [Color(hex: "#3B82F6").opacity(0.28), Color(hex: "#3B82F6").opacity(0.03)], startPoint: .top, endPoint: .bottom)
                        : LinearGradient(colors: [AppTheme.warningOrange.opacity(0.28), AppTheme.warningOrange.opacity(0.04)], startPoint: .bottom, endPoint: .top)
                    )

                    LineMark(
                        x: .value("日期", pt.date),
                        y: .value("余额", pt.balance)
                    )
                    .interpolationMethod(.stepEnd)
                    .lineStyle(StrokeStyle(lineWidth: 2.2))
                    .foregroundStyle(pt.balance >= 0 ? Color(hex: "#2563EB") : AppTheme.warningOrange)
                }
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 3)) { value in
                    AxisValueLabel {
                        if let d = value.as(Date.self) {
                            Text(Calendar.current.isDateInToday(d) ? "今天" : "\(Calendar.current.component(.month, from: d))月\(Calendar.current.component(.day, from: d))日")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(height: 148)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
    }
}

// MARK: - Account Editor & Adjust Balance Sheets

struct AccountEditorSheet: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let existing: Account?
    @State private var name: String = ""
    @State private var kind: AccountKind = .debit
    @State private var last4: String = ""
    @State private var currency: CurrencyCode = .cny
    @State private var balanceText: String = "0"
    @State private var brandID: String? = "cmb"
    @State private var primaryHex: String = "#D96674"
    @State private var secondaryHex: String = "#A62639"
    @State private var isLightText: Bool = true
    @State private var countsTowardNetWorth: Bool = true

    private let presets: [(label: String, brandID: String, c1: String, c2: String, light: Bool)] = [
        ("招商银行", "cmb", "#D96674", "#A62639", true),
        ("工商银行", "icbc", "#6C6E76", "#3C3E44", true),
        ("支付宝", "alipay", "#61A5FA", "#2E6BE6", true),
        ("微信", "wechat", "#5AD68A", "#29A35B", true),
        ("Plasma", "plasma", "#7A7FE0", "#464CB5", true),
        ("Apple Store", "appstore", "#DCE7FA", "#BACDF2", false),
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("卡面样式（带官方图标）") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(presets, id: \.brandID) { p in
                                Button {
                                    brandID = p.brandID
                                    primaryHex = p.c1
                                    secondaryHex = p.c2
                                    isLightText = p.light
                                    if name.isEmpty { name = p.label }
                                } label: {
                                    VStack(spacing: 4) {
                                        BrandIconView(brandID: p.brandID, size: 42, cornerRadius: 12)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12)
                                                    .strokeBorder(brandID == p.brandID ? AppTheme.budgetAccent : .clear, lineWidth: 2.5)
                                            )
                                        Text(p.label).font(.caption2).foregroundStyle(.primary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("基本信息") {
                    TextField("账户名称", text: $name)
                    Picker("类型", selection: $kind) {
                        ForEach(AccountKind.allCases) { k in Text(k.rawValue).tag(k) }
                    }
                    TextField("卡号后四位（可选）", text: $last4).keyboardType(.numberPad)
                    Picker("币种", selection: $currency) {
                        ForEach(CurrencyCode.allCases) { c in Text("\(c.chineseName) (\(c.rawValue))").tag(c) }
                    }
                    HStack {
                        Text("当前余额")
                        Spacer()
                        TextField("0.00", text: $balanceText)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                    }
                    Toggle("计入总净资产", isOn: $countsTowardNetWorth)
                }

                if let existing {
                    Section {
                        Button("删除该账户", role: .destructive) {
                            store.deleteAccount(existing.id)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? "添加账户" : "编辑账户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let acc = Account(
                            id: existing?.id ?? UUID(),
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? kind.rawValue : name,
                            kind: kind,
                            last4: String(last4.prefix(4)),
                            currency: currency,
                            balance: Double(balanceText) ?? 0,
                            brandID: brandID,
                            primaryHex: primaryHex,
                            secondaryHex: secondaryHex,
                            countsTowardNetWorth: countsTowardNetWorth,
                            isLightCardText: isLightText,
                            sortOrder: existing?.sortOrder ?? store.accounts.count
                        )
                        store.saveAccount(acc)
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let e = existing {
                    name = e.name; kind = e.kind; last4 = e.last4; currency = e.currency
                    balanceText = String(format: "%.2f", e.balance); brandID = e.brandID
                    primaryHex = e.primaryHex; secondaryHex = e.secondaryHex
                    isLightText = e.isLightCardText; countsTowardNetWorth = e.countsTowardNetWorth
                }
            }
        }
    }
}

struct AdjustBalanceSheet: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let account: Account
    @State private var text: String = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text("调整「\(account.name)」当前余额")
                    .font(.headline)
                    .padding(.top, 18)
                TextField("输入新余额", text: $text)
                    .keyboardType(.numbersAndPunctuation)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.secondary.opacity(0.12)))
                    .padding(.horizontal, 24)
                Spacer()
            }
            .navigationTitle("调余额")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确定") {
                        if let val = Double(text) {
                            store.adjustBalance(accountID: account.id, newBalance: val)
                        }
                        dismiss()
                    }
                }
            }
            .onAppear { text = String(format: "%.2f", account.balance) }
        }
        .presentationDetents([.fraction(0.32)])
    }
}
