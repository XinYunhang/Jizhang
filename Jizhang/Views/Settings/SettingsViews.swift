import SwiftUI
import UniformTypeIdentifiers

// MARK: - JSON Backup Document for FileExporter

struct LedgerJSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Settings Home (Matches Video 01:52 1:1)

struct SettingsHomeView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Group 1: Bookkeeping & Reminders
                    settingsCardGroup {
                        NavigationLink {
                            BookkeepingSettingsView()
                        } label: {
                            settingsRow(icon: "book.closed", title: "记账", subtitle: "每月预算、分类、周期账单", trailing: "")
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink {
                            ReminderSettingsView()
                        } label: {
                            settingsRow(icon: "bell", title: "账单提醒", subtitle: "周期账单到期前发通知", trailing: store.settings.reminderEnabled ? store.settings.reminderTimeString : "已关闭")
                        }
                    }

                    // Group 2: Network, AI Assistant, Exchange Rates
                    settingsCardGroup {
                        NavigationLink {
                            NetworkSettingsView()
                        } label: {
                            settingsRow(icon: "globe", title: "联网", subtitle: "更新汇率、AI 助手要用", trailing: store.settings.networkEnabled ? "开着" : "已关闭")
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink {
                            AIAssistantSettingsView()
                        } label: {
                            let status = store.settings.geminiAPIKey.isEmpty ? "未设置" : (store.settings.useGeminiAssistant ? "已开启" : "已配置")
                            settingsRow(icon: "sparkles", title: "AI 助手", subtitle: "Gemini API Key、模型", trailing: status)
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink {
                            ExchangeRateSettingsView()
                        } label: {
                            settingsRow(icon: "dollarsign.circle", title: "汇率", subtitle: "本位币、各币种折合多少", trailing: store.settings.baseCurrency.chineseName)
                        }
                    }

                    // Group 3: Data, Appearance, Haptics
                    settingsCardGroup {
                        NavigationLink {
                            DataManagementSettingsView()
                        } label: {
                            settingsRow(icon: "cylinder.split.1x2", title: "数据", subtitle: "导出、导入、示例数据", trailing: "")
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink {
                            AppearanceSettingsView()
                        } label: {
                            settingsRow(icon: "sun.max.trianglebadge.exclamationmark", title: "外观", subtitle: "深色模式、藏起金额、保护膜", trailing: store.settings.appearanceMode.rawValue)
                        }
                        Divider().padding(.leading, 56)
                        HStack(spacing: 14) {
                            Image(systemName: "iphone.radiowaves.left.and.right")
                                .font(.system(size: 19))
                                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("体验").font(.system(size: 16, weight: .semibold)).foregroundStyle(AppTheme.primaryInk(colorScheme))
                                Text("震动反馈").font(.system(size: 12)).foregroundStyle(AppTheme.secondaryInk(colorScheme))
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { store.settings.hapticsEnabled },
                                set: { store.settings.hapticsEnabled = $0; store.save() }
                            ))
                            .labelsHidden()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                    }

                    // Group 4: About
                    settingsCardGroup {
                        NavigationLink {
                            AboutAppView()
                        } label: {
                            settingsRow(icon: "info.circle", title: "关于", subtitle: "版本、液态玻璃框架与图标说明", trailing: "1.0.0")
                        }
                    }
                }
                .padding(18)
            }
            .background(AppTheme.pageBackground(colorScheme))
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func settingsCardGroup<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
    }

    private func settingsRow(icon: String, title: String, subtitle: String, trailing: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 19))
                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppTheme.primaryInk(colorScheme))
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
            }
            Spacer()
            if !trailing.isEmpty {
                Text(trailing)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk(colorScheme))
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AppTheme.secondaryInk(colorScheme).opacity(0.7))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

// MARK: - 1. Bookkeeping & Category Management

struct BookkeepingSettingsView: View {
    @Environment(LedgerStore.self) private var store
    @State private var budgetText: String = ""
    @State private var showBudgetEditor: Bool = false

    var body: some View {
        List {
            Section {
                Button {
                    budgetText = String(format: "%.0f", store.settings.monthlyBudget)
                    showBudgetEditor = true
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("每月预算").foregroundStyle(.primary)
                            Text("概览与报告里用来算还能花多少").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(store.formatAmount(store.settings.monthlyBudget, forceVisible: true))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }

                NavigationLink {
                    CategoryManagerView()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("分类")
                            Text("记账时可选的分类，改名字、图标、颜色和排序").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(store.categories.count) 个").foregroundStyle(.secondary)
                    }
                }

                NavigationLink {
                    RecurringListView()
                } label: {
                    HStack {
                        Text("周期账单管理")
                        Spacer()
                        Text("\(store.activeRecurringBills.count) 个在扣").foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Toggle(isOn: Binding(
                    get: { store.settings.autoRecordRecurring },
                    set: { store.settings.autoRecordRecurring = $0; store.save() }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("周期账单到期自动记一笔")
                        Text("订阅、话费、房租这类固定支出，到了扣款日自动记成一笔支出").font(.caption).foregroundStyle(.secondary)
                    }
                }

                DatePicker("开始记账日期", selection: Binding(
                    get: { store.settings.billingStartDate },
                    set: { store.settings.billingStartDate = $0; store.save() }
                ), displayedComponents: .date)
            }
        }
        .navigationTitle("记账")
        .alert("设置每月预算", isPresented: $showBudgetEditor) {
            TextField("金额", text: $budgetText).keyboardType(.decimalPad)
            Button("取消", role: .cancel) {}
            Button("保存") {
                if let val = Double(budgetText), val > 0 {
                    store.settings.monthlyBudget = val
                    store.save()
                }
            }
        }
    }
}

struct CategoryManagerView: View {
    @Environment(LedgerStore.self) private var store
    @State private var selectedKind: TransactionKind = .expense
    @State private var showAddCategory: Bool = false
    @State private var newName: String = ""
    @State private var newColorHex: String = "#5865D8"

    private var filtered: [CategoryItem] {
        store.categories.filter { $0.kind == selectedKind }.sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("类型", selection: $selectedKind) {
                Text("支出").tag(TransactionKind.expense)
                Text("收入").tag(TransactionKind.income)
            }
            .pickerStyle(.segmented)
            .padding()

            List {
                ForEach(filtered) { cat in
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 11).fill(Color(hex: cat.colorHex).opacity(0.16)).frame(width: 38, height: 38)
                            Image(systemName: cat.sfSymbol).foregroundStyle(Color(hex: cat.colorHex))
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(cat.name).font(.system(size: 15, weight: .semibold))
                            Text("记过 \(store.transactionCount(forCategory: cat.id)) 笔")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }
                .onMove { from, to in
                    var reordered = filtered
                    reordered.move(fromOffsets: from, toOffset: to)
                    for (idx, item) in reordered.enumerated() {
                        if let globalIdx = store.categories.firstIndex(where: { $0.id == item.id }) {
                            store.categories[globalIdx].sortOrder = idx
                        }
                    }
                    store.save()
                }
                .onDelete { offsets in
                    for idx in offsets {
                        let id = filtered[idx].id
                        store.categories.removeAll { $0.id == id }
                    }
                    store.save()
                }
            }
            .environment(\.editMode, .constant(.active))
        }
        .navigationTitle("分类")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showAddCategory = true } label: { Image(systemName: "plus") }
            }
        }
        .alert("新增分类", isPresented: $showAddCategory) {
            TextField("分类名称", text: $newName)
            Button("取消", role: .cancel) { newName = "" }
            Button("添加") {
                let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                let item = CategoryItem(
                    id: "custom_\(UUID().uuidString.prefix(6))",
                    name: trimmed,
                    kind: selectedKind,
                    sfSymbol: "tag.fill",
                    colorHex: newColorHex,
                    sortOrder: filtered.count
                )
                store.categories.append(item)
                store.save()
                newName = ""
            }
        }
    }
}

// MARK: - 2. Reminders

struct ReminderSettingsView: View {
    @Environment(LedgerStore.self) private var store

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: store.settings.reminderHour, minute: store.settings.reminderMinute, second: 0, of: Date()) ?? Date()
            },
            set: { newDate in
                store.settings.reminderHour = Calendar.current.component(.hour, from: newDate)
                store.settings.reminderMinute = Calendar.current.component(.minute, from: newDate)
                store.save()
                NotificationService.rescheduleAll(bills: store.recurringBills, settings: store.settings)
            }
        )
    }

    var body: some View {
        List {
            Section {
                Toggle(isOn: Binding(
                    get: { store.settings.reminderEnabled },
                    set: { enabled in
                        store.settings.reminderEnabled = enabled
                        store.save()
                        if enabled {
                            Task {
                                _ = await NotificationService.requestAuthorization()
                                NotificationService.rescheduleAll(bills: store.recurringBills, settings: store.settings)
                            }
                        } else {
                            NotificationService.rescheduleAll(bills: [], settings: store.settings)
                        }
                    }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("账单到期提醒")
                        Text("按每个账单设置的「提前几天」在设定时间发一条 iOS 系统通知").font(.caption).foregroundStyle(.secondary)
                    }
                }

                DatePicker("提醒时间", selection: reminderTimeBinding, displayedComponents: .hourAndMinute)

                Stepper("新加的账单默认：提前 \(store.settings.defaultRemindDaysBefore) 天", value: Binding(
                    get: { store.settings.defaultRemindDaysBefore },
                    set: { store.settings.defaultRemindDaysBefore = $0; store.save() }
                ), in: 0...14)
            }

            Section {
                Button {
                    NotificationService.sendTestNotification(sampleBill: store.activeRecurringBills.first)
                    store.showToast("发了一条，2 秒后看顶部通知栏")
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("发一条测试").foregroundStyle(.primary)
                        Text("马上收到一条提醒的样子；收不到的话检查系统「通知」权限").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("账单提醒")
    }
}

// MARK: - 3. Network

struct NetworkSettingsView: View {
    @Environment(LedgerStore.self) private var store

    var body: some View {
        List {
            Section {
                Toggle(isOn: Binding(
                    get: { store.settings.networkEnabled },
                    set: { store.settings.networkEnabled = $0; store.save() }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("允许联网")
                        Text("更新汇率和 AI 助手会用到。关掉后不会发出任何网络请求，账本只留在本机。").font(.caption).foregroundStyle(.secondary)
                    }
                }

                Toggle(isOn: Binding(
                    get: { store.settings.autoUpdateRatesOnLaunch },
                    set: { store.settings.autoUpdateRatesOnLaunch = $0; store.save() }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("打开时自动更新汇率")
                        Text("每天最多一次").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .disabled(!store.settings.networkEnabled)
            }
        }
        .navigationTitle("联网")
    }
}

// MARK: - 4. AI Assistant Settings

struct AIAssistantSettingsView: View {
    @Environment(LedgerStore.self) private var store
    @State private var showModelPicker: Bool = false

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Gemini API Key").font(.headline)
                    SecureField("粘贴你的 Google AI Studio API Key", text: Binding(
                        get: { store.settings.geminiAPIKey },
                        set: { store.settings.geminiAPIKey = $0; store.save() }
                    ))
                    Text("填上之后，助手可以调用 Gemini 回答更复杂的财务问题；不填则默认纯本机离线查询。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Toggle(isOn: Binding(
                    get: { store.settings.useGeminiAssistant },
                    set: { store.settings.useGeminiAssistant = $0; store.save() }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("用 Gemini 回答")
                        Text("问题和脱敏账本摘要会发给 Google 服务器；关掉或连不上时回退本机回答").font(.caption).foregroundStyle(.secondary)
                    }
                }

                Button {
                    showModelPicker = true
                } label: {
                    HStack {
                        Text("模型").foregroundStyle(.primary)
                        Spacer()
                        Text(store.settings.geminiModelID).foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("AI 助手")
        .sheet(isPresented: $showModelPicker) {
            NavigationStack {
                List {
                    ForEach(GeminiAssistantClient.availableModels, id: \.id) { m in
                        Button {
                            store.settings.geminiModelID = m.id
                            store.save()
                            showModelPicker = false
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(m.name).font(.headline).foregroundStyle(.primary)
                                    Text(m.desc).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if store.settings.geminiModelID == m.id {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(AppTheme.budgetAccent)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("选模型")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium])
        }
    }
}

// MARK: - 5. Exchange Rates (Fiat + Crypto)

struct ExchangeRateSettingsView: View {
    @Environment(LedgerStore.self) private var store
    @State private var editingCurrency: CurrencyCode? = nil
    @State private var rateInput: String = ""

    var body: some View {
        List {
            Section {
                Picker("本位币", selection: Binding(
                    get: { store.settings.baseCurrency },
                    set: { store.settings.baseCurrency = $0; store.save() }
                )) {
                    ForEach(CurrencyCode.fiatCases) { c in
                        Text("\(c.chineseName) (\(c.rawValue))").tag(c)
                    }
                }

                Button {
                    Task { await store.refreshExchangeRates() }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("联网更新汇率").foregroundStyle(.primary)
                            Text("上次更新：\(store.ratesUpdatedAt, style: .date)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if store.isRefreshingRates {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise").foregroundStyle(AppTheme.budgetAccent)
                        }
                    }
                }
            }

            Section("1 单位折合人民币（法币 · 点击可手动微调）") {
                ForEach(CurrencyCode.fiatCases.filter { $0 != .cny }) { cur in
                    rateRow(cur)
                }
            }

            Section("虚拟币（1 单位折合人民币）") {
                ForEach(CurrencyCode.cryptoCases) { cur in
                    rateRow(cur)
                }
            }
        }
        .navigationTitle("汇率")
        .alert("修改 \(editingCurrency?.chineseName ?? "") 汇率", isPresented: Binding(
            get: { editingCurrency != nil },
            set: { if !$0 { editingCurrency = nil } }
        )) {
            TextField("1 单位折合人民币", text: $rateInput).keyboardType(.decimalPad)
            Button("取消", role: .cancel) { editingCurrency = nil }
            Button("保存") {
                if let cur = editingCurrency, let val = Double(rateInput), val > 0 {
                    store.exchangeRates[cur.rawValue] = val
                    store.save()
                }
                editingCurrency = nil
            }
        }
    }

    private func rateRow(_ cur: CurrencyCode) -> some View {
        let rate = store.rateToCNY(for: cur)
        return Button {
            editingCurrency = cur
            rateInput = String(format: "%.4f", rate)
        } label: {
            HStack {
                Text("\(cur.chineseName) \(cur.rawValue)")
                    .foregroundStyle(.primary)
                Spacer()
                Text(rate >= 100 ? String(format: "%.2f", rate) : String(format: "%.4f", rate))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
            }
        }
    }
}

// MARK: - 6. Data Management (JSON Export / Import / Sample Data Reset)

struct DataManagementSettingsView: View {
    @Environment(LedgerStore.self) private var store
    @State private var showExporter: Bool = false
    @State private var showImporter: Bool = false
    @State private var showClearAlert: Bool = false
    @State private var exportDoc: LedgerJSONDocument = LedgerJSONDocument(data: Data())

    var body: some View {
        List {
            Section {
                Button {
                    if let data = store.exportJSONData() {
                        exportDoc = LedgerJSONDocument(data: data)
                        showExporter = true
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("导出数据").foregroundStyle(.primary)
                        Text("存成一个 JSON 文件，放手机里或网盘都行；换手机、误删时可以导回来").font(.caption).foregroundStyle(.secondary)
                    }
                }

                Button {
                    showImporter = true
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("导入数据").foregroundStyle(.primary)
                        Text("选一个之前导出的 JSON 文件，会替换当前全部数据").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Button(role: .destructive) {
                    showClearAlert = true
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("清空全部数据")
                        Text("删除当前所有流水、账户和周期账单，从今天开始记你自己的账").font(.caption).foregroundStyle(.secondary)
                    }
                }

                Button {
                    store.loadSampleData()
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("载入示例数据").foregroundStyle(AppTheme.budgetAccent)
                        Text("体验完整的票根栈、撕膜卡片、多币种订阅与余额推演").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("数据")
        .fileExporter(
            isPresented: $showExporter,
            document: exportDoc,
            contentType: .json,
            defaultFilename: "记账备份-\(ISO8601DateFormatter().string(from: Date()).prefix(10))"
        ) { result in
            if case .success = result {
                store.showToast("已成功导出 JSON 备份文件")
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    _ = store.importJSONData(data)
                }
            }
        }
        .alert("清空全部数据？", isPresented: $showClearAlert) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                store.clearAllDataToEmpty()
            }
        } message: {
            Text("会删除所有流水、账户、周期账单和欠款，设置和汇率保留。从今天开始记你自己的账。")
        }
    }
}

// MARK: - 7. Appearance Settings (Matches Video 02:19.8 1:1!)

struct AppearanceSettingsView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        Image(systemName: "sun.max.trianglebadge.exclamationmark")
                            .font(.system(size: 18))
                        Text("深色模式")
                            .font(.system(size: 17, weight: .bold))
                    }
                    Text("选「跟随系统」时，手机切到深色，记账也跟着变")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)

                    // 3 Visual Phone Miniature Cards
                    HStack(spacing: 12) {
                        ForEach(AppearanceMode.allCases) { mode in
                            let selected = store.settings.appearanceMode == mode
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    store.settings.appearanceMode = mode
                                }
                                store.hapticSelection()
                                store.save()
                            } label: {
                                VStack(spacing: 10) {
                                    appearanceThumbnail(mode: mode)
                                        .frame(height: 112)
                                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                .strokeBorder(selected ? AppTheme.primaryInk(colorScheme) : Color.secondary.opacity(0.2), lineWidth: selected ? 2.5 : 1)
                                        )

                                    HStack(spacing: 5) {
                                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 15))
                                            .foregroundStyle(selected ? AppTheme.primaryInk(colorScheme) : .secondary)
                                        Text(mode.rawValue)
                                            .font(.system(size: 13, weight: selected ? .bold : .medium))
                                            .foregroundStyle(selected ? AppTheme.primaryInk(colorScheme) : .secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Divider()

                // Hide all amounts toggle
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 18))
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("藏起全部金额")
                            .font(.system(size: 16, weight: .bold))
                        Text("所有页面的金额都换成 ••••，给别人看手机时用。概览「本月支出」旁边的眼睛也能一键开关")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.settings.hideAllAmounts },
                        set: { store.settings.hideAllAmounts = $0; store.save() }
                    ))
                    .labelsHidden()
                }

                Divider()

                // Card Protective Film Toggle
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "rectangle.on.rectangle.angled")
                        .font(.system(size: 18))
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("卡片保护膜")
                            .font(.system(size: 16, weight: .bold))
                        Text("钱包与概览里的账户卡片默认贴膜遮挡余额，从右侧拉耳横撕或斜撕即可查看；中途松手会弹回")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.settings.cardFilmEnabled },
                        set: {
                            store.settings.cardFilmEnabled = $0
                            if $0 { store.revealedFilmAccountIDs.removeAll() }
                            store.save()
                        }
                    ))
                    .labelsHidden()
                }
            }
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
            .padding(18)
        }
        .background(AppTheme.pageBackground(colorScheme))
        .navigationTitle("外观")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func appearanceThumbnail(mode: AppearanceMode) -> some View {
        switch mode {
        case .light:
            miniMockup(isDark: false)
        case .dark:
            miniMockup(isDark: true)
        case .system:
            ZStack {
                miniMockup(isDark: false)
                miniMockup(isDark: true)
                    .mask(
                        GeometryReader { geo in
                            Path { p in
                                p.move(to: CGPoint(x: geo.size.width * 0.62, y: 0))
                                p.addLine(to: CGPoint(x: geo.size.width, y: 0))
                                p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                                p.addLine(to: CGPoint(x: geo.size.width * 0.34, y: geo.size.height))
                                p.closeSubpath()
                            }
                        }
                    )
            }
        }
    }

    private func miniMockup(isDark: Bool) -> some View {
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(
                    colors: isDark ? [Color(hex: "#382117"), Color(hex: "#1E1410")] : [Color(hex: "#C57C5B"), Color(hex: "#E5B49A")],
                    startPoint: .top,
                    endPoint: .bottom
                )
                RoundedRectangle(cornerRadius: 8)
                    .fill(isDark ? Color(hex: "#25262B") : .white)
                    .frame(width: 38, height: 42)
                    .overlay {
                        VStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 4).fill(Color(hex: "#D96B42")).frame(width: 16, height: 16)
                            Capsule().fill(isDark ? Color.white.opacity(0.6) : Color.black.opacity(0.6)).frame(width: 20, height: 3)
                        }
                    }
            }
            .frame(height: 62)

            VStack(alignment: .leading, spacing: 6) {
                Capsule().fill(isDark ? Color.white.opacity(0.3) : Color.black.opacity(0.18)).frame(width: 28, height: 4)
                Capsule().fill(isDark ? Color.white.opacity(0.55) : Color.black.opacity(0.35)).frame(width: 52, height: 6)
                Capsule().fill(isDark ? Color.white.opacity(0.2) : Color.black.opacity(0.12)).frame(width: 40, height: 4)
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(isDark ? Color(hex: "#151518") : Color(hex: "#F6F6F9"))
        }
    }
}

// MARK: - 8. About View

struct AboutAppView: View {
    var body: some View {
        List {
            Section {
                VStack(spacing: 12) {
                    Image(systemName: "ticket.fill")
                        .font(.system(size: 42))
                        .foregroundStyle(Color(hex: "#C76342"))
                        .padding(18)
                        .background(RoundedRectangle(cornerRadius: 22).fill(Color(hex: "#C76342").opacity(0.14)))
                    Text("记账")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                    Text("版本 1.0.0 · iOS 26 Liquid Glass 原生版")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }

            Section("特性说明") {
                Label("全原生 SwiftUI + iOS 26 液态玻璃交互框架", systemImage: "sparkles")
                Label("Metal 水波焦散玻璃月历与 3D 卡片保护膜", systemImage: "wand.and.stars")
                Label("内置 77 个真实官方品牌图标，离线极速渲染", systemImage: "app.badge.checkmark")
                Label("本地优先存储，所有账本数据保存在本机", systemImage: "lock.shield")
            }
        }
        .navigationTitle("关于")
        .navigationBarTitleDisplayMode(.inline)
    }
}
