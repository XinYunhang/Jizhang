import SwiftUI
import Charts

struct WalletTabView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var onOpenSettings: () -> Void
    var onOpenAddForAccount: (UUID, TransactionKind) -> Void

    @State private var displayCurrency: CurrencyCode = .cny
    @State private var expandedAccountID: UUID? = nil
    @State private var showAccountEditor: Bool = false
    @State private var editingAccount: Account? = nil
    @State private var adjustingAccount: Account? = nil

    private var expandedAccount: Account? {
        guard let id = expandedAccountID else { return nil }
        return store.accounts.first { $0.id == id }
    }

    var body: some View {
        let nw = store.netWorth(in: displayCurrency)
        let shortfall = store.allAccountShortfalls()

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                // Header
                HStack {
                    Text("钱包")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                    Spacer()

                    GlassEffectContainer(spacing: 10) {
                        HStack(spacing: 10) {
                            Button {
                                store.hapticImpact(.light)
                                onOpenSettings()
                            } label: {
                                Image(systemName: "gearshape")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                    .frame(width: 44, height: 44)
                            }
                            .glassEffect(.regular.interactive(), in: Circle())

                            Button {
                                store.hapticImpact(.light)
                                editingAccount = nil
                                showAccountEditor = true
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                    .frame(width: 44, height: 44)
                            }
                            .glassEffect(.regular.interactive(), in: Circle())
                        }
                    }
                }
                .padding(.top, 10)

                // Net Worth Header + Currency Picker + Film Re-apply Pill
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Button { store.togglePrivacyMask() } label: {
                            HStack(spacing: 5) {
                                Text("净资产")
                                    .font(.system(size: 13, weight: .medium))
                                Image(systemName: store.settings.hideAllAmounts ? "eye.slash" : "eye")
                                    .font(.system(size: 12))
                            }
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        if let exp = expandedAccount,
                           store.settings.cardFilmEnabled,
                           store.revealedFilmAccountIDs.contains(exp.id) {
                            Button {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                    _ = store.revealedFilmAccountIDs.remove(exp.id)
                                }
                                store.hapticImpact(.light)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "rectangle.on.rectangle")
                                        .font(.system(size: 11))
                                    Text("贴回保护膜")
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(alignment: .center) {
                        SplitAmountText(
                            amount: nw,
                            currency: displayCurrency,
                            integerSize: 34,
                            fractionSize: 20,
                            symbolSize: 22,
                            color: AppTheme.primaryInk(colorScheme)
                        )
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
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(AppTheme.elevatedSurface(colorScheme)))
                        }
                    }

                    if store.accounts.isEmpty {
                        Text("0 个账户")
                            .font(.system(size: 13))
                            .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    } else {
                        HStack(spacing: 4) {
                            Text("\(store.accounts.count) 个账户")
                            if shortfall.shortAccounts.count > 0 {
                                Text("· \(shortfall.shortAccounts.count) 张扣账单不够 · 缺口")
                                Text(store.formatAmount(shortfall.totalGapBase))
                                    .fontWeight(.bold)
                                    .foregroundStyle(AppTheme.warningOrange)
                            } else {
                                Text("· 所有账单余额充足")
                                    .foregroundStyle(AppTheme.incomeGreen)
                            }
                        }
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    }
                }

                // Body: Empty State vs Apple Wallet Stack vs Expanded Account Detail
                if store.accounts.isEmpty {
                    emptyWalletView
                } else if let expanded = expandedAccount {
                    expandedWalletDetail(expanded)
                } else {
                    collapsedAppleWalletStack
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
    }

    // MARK: - Collapsed Apple Wallet Card Stack

    private var collapsedAppleWalletStack: some View {
        let stripHeight: CGFloat = 68
        let fullCardHeight: CGFloat = 186
        let totalHeight = CGFloat(max(store.accounts.count - 1, 0)) * stripHeight + fullCardHeight

        return ZStack(alignment: .top) {
            ForEach(Array(store.accounts.enumerated()), id: \.element.id) { idx, acc in
                WalletCardSurface(
                    account: acc,
                    shortfall: store.forecast(for: acc),
                    isExpanded: false
                )
                .frame(height: fullCardHeight)
                .offset(y: CGFloat(idx) * stripHeight)
                .onTapGesture {
                    store.hapticImpact(.medium)
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                        expandedAccountID = acc.id
                    }
                }
            }
        }
        .frame(height: totalHeight)
    }

    // MARK: - Expanded Account Card + Mini Deck + Actions + Forecast + History

    private func expandedWalletDetail(_ acc: Account) -> some View {
        let info = store.forecast(for: acc)
        let otherAccounts = store.accounts.filter { $0.id != acc.id }
        let accTxs = store.transactions.filter { $0.accountID == acc.id || $0.toAccountID == acc.id }
        let monthTxs = accTxs.filter { Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month) }
        let mOut = monthTxs.filter { $0.kind == .expense || ($0.kind == .transfer && $0.accountID == acc.id) }
            .reduce(0) { $0 + store.convert($1.amount, from: $1.currency, to: acc.currency) }
        let mIn = monthTxs.filter { $0.kind == .income || ($0.kind == .transfer && $0.toAccountID == acc.id) }
            .reduce(0) { $0 + store.convert($1.amount, from: $1.currency, to: acc.currency) }
        let monthNum = Calendar.current.component(.month, from: Date())

        return VStack(alignment: .leading, spacing: 16) {
            // 1. Hero Expanded Card with 3D Protective Film
            WalletCardSurface(account: acc, shortfall: info, isExpanded: true)
                .frame(height: 198)
                .onTapGesture {
                    // Tap top header strip to return to full stack
                    if !store.settings.cardFilmEnabled || store.revealedFilmAccountIDs.contains(acc.id) {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
                            expandedAccountID = nil
                        }
                    }
                }

            // 2. Remaining Compact Mini-Deck (tap to switch cards or return)
            if !otherAccounts.isEmpty {
                let visibleOthers = Array(otherAccounts.prefix(5))
                let miniStep: CGFloat = 10
                ZStack(alignment: .top) {
                    ForEach(Array(visibleOthers.enumerated()), id: \.element.id) { idx, other in
                        let isFrontMini = idx == visibleOthers.count - 1
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(LinearGradient(colors: [Color(hex: other.primaryHex), Color(hex: other.secondaryHex)], startPoint: .leading, endPoint: .trailing))
                                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.45), lineWidth: 1))
                            if isFrontMini {
                                HStack(spacing: 10) {
                                    BrandIconView(brandID: other.brandID, fallbackSymbol: "creditcard", fallbackHex: other.secondaryHex, size: 30, cornerRadius: 15)
                                    Text(other.name)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(other.isLightCardText ? .white : Color(hex: "#1C1C1E"))
                                    Spacer()
                                    Text(other.subtitleDisplay)
                                        .font(.system(size: 13))
                                        .foregroundStyle(other.isLightCardText ? .white.opacity(0.8) : .secondary)
                                }
                                .padding(.horizontal, 16)
                            }
                        }
                        .frame(height: 60)
                        .padding(.horizontal, CGFloat(visibleOthers.count - 1 - idx) * 6)
                        .offset(y: CGFloat(idx) * miniStep)
                        .onTapGesture {
                            store.hapticSelection()
                            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                                if isFrontMini {
                                    expandedAccountID = other.id
                                } else {
                                    expandedAccountID = nil
                                }
                            }
                        }
                    }
                }
                .frame(height: CGFloat(visibleOthers.count - 1) * miniStep + 60)
            }

            // 3. Four-Action Toolbar ("记一笔 / 转账 / 调余额 / 编辑")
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

            // 4. Account Monthly Stats Row
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(monthNum)月支出").font(.system(size: 12)).foregroundStyle(.secondary)
                    Text(store.formatAmount(mOut, currency: acc.currency))
                        .font(.system(size: 15, weight: .bold, design: .rounded)).monospacedDigit()
                }
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(monthNum)月收入").font(.system(size: 12)).foregroundStyle(.secondary)
                    Text(store.formatAmount(mIn, currency: acc.currency))
                        .font(.system(size: 15, weight: .bold, design: .rounded)).monospacedDigit()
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

            // 5. Balance Forecast Step Chart ("余额推演")
            BalanceForecastCard(account: acc, info: info)

            // 6. Account Recent Ledger with Stamped Torn Ticket Rows
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("最近流水")
                        .font(.system(size: 15, weight: .bold))
                    Spacer()
                    Text("\(accTxs.count) 笔")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }

                if accTxs.isEmpty {
                    Text("这个账户还没有流水记录")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 22)
                        .background(RoundedRectangle(cornerRadius: 18).fill(AppTheme.cardSurface(colorScheme)))
                } else {
                    VStack(spacing: 10) {
                        ForEach(accTxs.prefix(10)) { tx in
                            TornTicketTransactionRow(transaction: tx)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Empty Wallet View (Matches 02:41 Keyframe)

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
                Text("点一张卡看这个账户的流水，也可以直接从这里记一笔或转账。余额会跟着记账自动变动，和实际对不上时用「调余额」改一下。信用卡显示的是欠款，还款就是从别的账户转进来。绑卡自动扣的账户（比如 Apple Store 区域）不计余额，只统计支出。")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                    .lineSpacing(3)
            }
            .padding(.top, 6)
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
            .frame(height: 66)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Metallic Apple Wallet Card Surface + 3D Peel Film

struct WalletCardSurface: View {
    @Environment(LedgerStore.self) private var store
    let account: Account
    let shortfall: AccountShortfallInfo
    let isExpanded: Bool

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
        let fg: Color = account.isLightCardText ? .white : Color(hex: "#18181B")
        let subFg: Color = account.isLightCardText ? .white.opacity(0.82) : Color(hex: "#52525B")

        ZStack {
            // Base Card Gradient
            LinearGradient(
                colors: [Color(hex: account.primaryHex), Color(hex: account.secondaryHex)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Diagonal Metallic Silk Light Streak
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
                // Header strip (always visible even when stacked!)
                HStack(spacing: 12) {
                    BrandIconView(
                        brandID: account.brandID,
                        fallbackSymbol: "creditcard.fill",
                        fallbackHex: account.secondaryHex,
                        size: 34,
                        cornerRadius: 17,
                        showBorder: true
                    )
                    Text(account.name)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(fg)
                    Spacer()
                    Text(account.subtitleDisplay)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(subFg)
                }

                Spacer()

                // Balance Block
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

                // Footer Status Pill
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
            .padding(18)

            // 3D Peelable Privacy Film ONLY on Expanded Card
            if isExpanded {
                PeelFilmOverlay(
                    isCompact: false,
                    isLightCardText: account.isLightCardText,
                    isPeeledOff: isPeeledBinding
                ) {
                    store.hapticImpact(.medium)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.55), lineWidth: 1.2)
        )
        .shadow(color: .black.opacity(0.14), radius: 12, y: 6)
    }
}

// MARK: - Balance Forecast Step Chart ("余额推演")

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
                        ForEach(AccountKind.allCases) { k in
                            Text(k.rawValue).tag(k)
                        }
                    }
                    TextField("卡号后四位（可选）", text: $last4)
                        .keyboardType(.numberPad)
                    Picker("币种", selection: $currency) {
                        ForEach(CurrencyCode.allCases) { c in
                            Text("\(c.chineseName) (\(c.rawValue))").tag(c)
                        }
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
                    name = e.name
                    kind = e.kind
                    last4 = e.last4
                    currency = e.currency
                    balanceText = String(format: "%.2f", e.balance)
                    brandID = e.brandID
                    primaryHex = e.primaryHex
                    secondaryHex = e.secondaryHex
                    isLightText = e.isLightCardText
                    countsTowardNetWorth = e.countsTowardNetWorth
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
            .onAppear {
                text = String(format: "%.2f", account.balance)
            }
        }
        .presentationDetents([.fraction(0.32)])
    }
}
