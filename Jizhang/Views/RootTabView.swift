import SwiftUI

enum RootTab: Hashable {
    case overview
    case calendar
    case report
    case wallet
    case search
}

struct RootTabView: View {
    @Environment(LedgerStore.self) private var store

    @State private var selectedTab: RootTab = .overview
    @State private var showAddSheet: Bool = false
    @State private var addPreselectedAccountID: UUID? = nil
    @State private var addInitialKind: TransactionKind = .expense
    @State private var showAssistantSheet: Bool = false
    @State private var showSettingsSheet: Bool = false

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                Tab("概览", systemImage: "list.bullet.rectangle.portrait", value: RootTab.overview) {
                    OverviewTabView(
                        selectedTab: $selectedTab,
                        onOpenAdd: {
                            addPreselectedAccountID = nil
                            addInitialKind = .expense
                            showAddSheet = true
                        },
                        onOpenAssistant: {
                            showAssistantSheet = true
                        },
                        onOpenSettings: {
                            showSettingsSheet = true
                        }
                    )
                }

                Tab("日历", systemImage: "calendar", value: RootTab.calendar) {
                    CalendarTabView(
                        onOpenAdd: {
                            addPreselectedAccountID = nil
                            addInitialKind = .expense
                            showAddSheet = true
                        }
                    )
                }

                Tab("报告", systemImage: "chart.bar", value: RootTab.report) {
                    ReportTabView()
                }

                Tab("钱包", systemImage: "wallet.bifold", value: RootTab.wallet) {
                    WalletTabView(
                        onOpenAddForAccount: { accID, kind in
                            addPreselectedAccountID = accID
                            addInitialKind = kind
                            showAddSheet = true
                        }
                    )
                }

                Tab(value: RootTab.search, role: .search) {
                    SearchLedgerView(
                        onOpenAssistant: {
                            showAssistantSheet = true
                        }
                    )
                }
            }
            .tabBarMinimizeBehavior(.onScrollDown)

            if let toast = store.toastMessage {
                HStack(spacing: 8) {
                    Image(systemName: store.toastIsWarning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(store.toastIsWarning ? AppTheme.warningOrange : .white)
                    Text(toast)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
                .background(Capsule().fill(Color.black.opacity(0.84)))
                .shadow(color: .black.opacity(0.22), radius: 12, y: 6)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(999)
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddTransactionSheet(
                preselectedAccountID: addPreselectedAccountID,
                initialKind: addInitialKind
            )
        }
        .sheet(isPresented: $showAssistantSheet) {
            AssistantSheetView()
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsHomeView()
        }
        .onChange(of: store.pendingShortcutScanRequested) { _, requested in
            if requested {
                store.pendingShortcutScanRequested = false
                showAssistantSheet = true
            }
        }
        .onChange(of: store.pendingQuickAddRequested) { _, requested in
            if requested {
                store.pendingQuickAddRequested = false
                addPreselectedAccountID = nil
                addInitialKind = .expense
                showAddSheet = true
            }
        }
        .onOpenURL { url in
            Task { await store.handleDeepLink(url) }
        }
        .task {
            if store.settings.networkEnabled && store.settings.autoUpdateRatesOnLaunch {
                if !Calendar.current.isDateInToday(store.ratesUpdatedAt) {
                    await store.refreshExchangeRates()
                }
            }
        }
    }
}
