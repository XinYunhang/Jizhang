import SwiftUI
import UniformTypeIdentifiers
import UIKit

// MARK: - JSON Backup Document

struct LedgerJSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Settings Home

struct SettingsHomeView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    settingsCardGroup {
                        NavigationLink { BookkeepingSettingsView() } label: {
                            settingsRow(icon: "book.closed", title: "记账", subtitle: "每月预算、分类、周期账单", trailing: "")
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink { ReminderSettingsView() } label: {
                            settingsRow(icon: "bell", title: "账单提醒", subtitle: "周期账单到期前发通知", trailing: store.settings.reminderEnabled ? "已开启" : "已关闭")
                        }
                    }

                    settingsCardGroup {
                        NavigationLink { NetworkSettingsView() } label: {
                            settingsRow(icon: "globe", title: "联网", subtitle: "更新汇率、AI 识图、MCP 同步", trailing: store.settings.networkEnabled ? "开着" : "已关闭")
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink { AIAssistantSettingsView() } label: {
                            let status = store.settings.aiAPIKey.isEmpty ? "V4.1 Flash" : store.settings.aiModelID
                            settingsRow(icon: "sparkles", title: "AI 助手与识图", subtitle: "DeepSeek V4.1 Flash 原生看图、多笔拆分", trailing: status)
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink { MCPSyncSettingsView() } label: {
                            let mcpStatus = store.settings.mcpServerURL.isEmpty ? "未配置" : "已连接"
                            settingsRow(icon: "network.badge.shield.half.filled", title: "MCP / Agent 同步", subtitle: "免费 Cloudflare Workers 同步给个人 Agent", trailing: mcpStatus)
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink { ExchangeRateSettingsView() } label: {
                            settingsRow(icon: "dollarsign.circle", title: "汇率", subtitle: "本位币、各币种折合多少", trailing: store.settings.baseCurrency.chineseName)
                        }
                    }

                    settingsCardGroup {
                        NavigationLink { DataManagementSettingsView() } label: {
                            settingsRow(icon: "cylinder.split.1x2", title: "数据", subtitle: "微信/支付宝 CSV 导入、JSON 备份与清空", trailing: "")
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink { AppearanceSettingsView() } label: {
                            settingsRow(icon: "sun.max.trianglebadge.exclamationmark", title: "外观", subtitle: "深色模式、藏起全部金额", trailing: store.settings.appearanceMode.rawValue)
                        }
                        Divider().padding(.leading, 56)
                        HStack(spacing: 14) {
                            Image(systemName: "iphone.radiowaves.left.and.right")
                                .font(.system(size: 19))
                                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("体验").font(.system(size: 16, weight: .semibold)).foregroundStyle(AppTheme.primaryInk(colorScheme))
                                Text("齿轮震动与操作触感反馈").font(.system(size: 12)).foregroundStyle(AppTheme.secondaryInk(colorScheme))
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

                    settingsCardGroup {
                        NavigationLink { AboutAppView() } label: {
                            settingsRow(icon: "info.circle", title: "关于", subtitle: "版本、液态玻璃框架与图标说明", trailing: "1.2.0")
                        }
                    }
                }
                .padding(18)
            }
            .background(AppTheme.pageBackground(colorScheme))
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } }
            }
        }
    }

    private func settingsCardGroup<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(AppTheme.cardSurface(colorScheme)))
    }

    private func settingsRow(icon: String, title: String, subtitle: String, trailing: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 19))
                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(AppTheme.primaryInk(colorScheme))
                Text(subtitle).font(.system(size: 12)).foregroundStyle(AppTheme.secondaryInk(colorScheme))
            }
            Spacer()
            if !trailing.isEmpty {
                Text(trailing).font(.system(size: 13.5, weight: .medium)).foregroundStyle(AppTheme.secondaryInk(colorScheme))
            }
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(AppTheme.secondaryInk(colorScheme).opacity(0.7))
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

                NavigationLink { CategoryManagerView() } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("分类")
                            Text("记账时可选的分类，支持拖拽排序与新增").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(store.categories.count) 个").foregroundStyle(.secondary)
                    }
                }

                NavigationLink { RecurringListView() } label: {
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
                            Text("记过 \(store.transactionCount(forCategory: cat.id)) 笔").font(.caption).foregroundStyle(.secondary)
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
                let item = CategoryItem(id: "custom_\(UUID().uuidString.prefix(6))", name: trimmed, kind: selectedKind, sfSymbol: "tag.fill", colorHex: "#5865D8", sortOrder: filtered.count)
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
                        Text("按每个账单设置的「提前几天」发送 iOS 系统通知").font(.caption).foregroundStyle(.secondary)
                    }
                }

                Stepper("新加的账单默认：提前 \(store.settings.defaultRemindDaysBefore) 天", value: Binding(
                    get: { store.settings.defaultRemindDaysBefore },
                    set: { store.settings.defaultRemindDaysBefore = $0; store.save() }
                ), in: 0...14)
            }

            Section {
                Button {
                    NotificationService.sendTestNotification(sampleBill: store.activeRecurringBills.first)
                    store.showToast("发了一条测试通知，2 秒后查看通知栏")
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("发一条测试").foregroundStyle(.primary)
                        Text("马上收到一条提醒效果；收不到请检查系统通知权限").font(.caption).foregroundStyle(.secondary)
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
                        Text("更新汇率、DeepSeek AI 识图、MCP 同步会用到；关掉后纯离线运行。").font(.caption).foregroundStyle(.secondary)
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

// MARK: - 4. AI Assistant Settings (Default: DeepSeek API + iOS Shortcuts Guide!)

struct AIAssistantSettingsView: View {
    @Environment(LedgerStore.self) private var store
    @State private var showModelPicker: Bool = false

    var body: some View {
        List {
            Section("服务商（默认 DeepSeek）") {
                Picker("AI 服务商", selection: Binding(
                    get: { store.settings.aiProvider },
                    set: { next in
                        store.settings.aiProvider = next
                        store.settings.aiBaseURL = next.defaultBaseURL
                        store.settings.aiModelID = next.defaultModelID
                        store.save()
                    }
                )) {
                    ForEach(AIProviderKind.allCases) { p in
                        Text(p.rawValue).tag(p)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(store.settings.aiProvider.rawValue) API Key").font(.headline)
                    SecureField("sk-...", text: Binding(
                        get: { store.settings.aiAPIKey },
                        set: { store.settings.aiAPIKey = $0; store.save() }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                }

                if store.settings.aiProvider != .gemini {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("接口地址 (Base URL)").font(.subheadline).foregroundStyle(.secondary)
                        TextField("https://api.deepseek.com", text: Binding(
                            get: { store.settings.aiBaseURL },
                            set: { store.settings.aiBaseURL = $0; store.save() }
                        ))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.footnote.monospaced())
                    }
                }

                Button { showModelPicker = true } label: {
                    HStack {
                        Text("模型").foregroundStyle(.primary)
                        Spacer()
                        Text(store.settings.aiModelID).foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                    }
                }

                Toggle(isOn: Binding(
                    get: { store.settings.useAIAssistant },
                    set: { store.settings.useAIAssistant = $0; store.save() }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("启用 AI 问答与原生看图解析")
                        Text("DeepSeek V4.1 Flash (deepseek-flash) 支持直接看图识账与一句话拆多笔，断网时自动降级到 Apple 本地 Vision").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            Section("iOS 快捷指令 · 随时截屏一键记账") {
                VStack(alignment: .leading, spacing: 8) {
                    Label("方式一：原生 App Intents（无需打开 App）", systemImage: "bolt.fill")
                        .font(.subheadline.bold())
                    Text("1. 打开系统「快捷指令」App，新建快捷指令\n2. 添加动作「截屏」\n3. 添加动作「记账 -> AI 识图一键记账」，传入上一步的「截屏」\n4. 在系统「设置 -> 辅助功能 -> 轻点背面（或操作按钮）」绑定此快捷指令，支付完背敲两下自动入账！")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)

                    Divider().padding(.vertical, 2)

                    Label("方式二：URL Scheme 快速调用", systemImage: "link")
                        .font(.subheadline.bold())
                    Text("也可在快捷指令中「截屏 -> 拷贝到剪贴板 -> 打开 URL：jizhang://scan」触发识图入账。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
        .navigationTitle("AI 助手与识图")
        .sheet(isPresented: $showModelPicker) {
            NavigationStack {
                List {
                    ForEach(AIAssistantClient.models(for: store.settings.aiProvider), id: \.id) { m in
                        Button {
                            store.settings.aiModelID = m.id
                            store.save()
                            showModelPicker = false
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(m.name).font(.headline).foregroundStyle(.primary)
                                    Text(m.desc).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if store.settings.aiModelID == m.id {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(AppTheme.budgetAccent)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("选择模型")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium])
        }
    }
}

// MARK: - 5. Free Cloudflare Workers MCP Sync Settings (Notion #14)

struct MCPSyncSettingsView: View {
    @Environment(LedgerStore.self) private var store

    private var mcpEndpointPreview: String {
        let base = store.settings.mcpServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let clean = base.hasSuffix("/") ? String(base.dropLast()) : base
        return clean.isEmpty ? "https://jizhang-mcp.<你的子域>.workers.dev/mcp" : "\(clean)/mcp"
    }

    var body: some View {
        List {
            Section("免费 Cloudflare Workers MCP 服务器") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("服务器地址").font(.caption).foregroundStyle(.secondary)
                    TextField("https://jizhang-mcp.xxx.workers.dev", text: Binding(
                        get: { store.settings.mcpServerURL },
                        set: { store.settings.mcpServerURL = $0; store.save() }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.footnote.monospaced())
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("访问密钥 (Bearer Token)").font(.caption).foregroundStyle(.secondary)
                    SecureField("与 Worker 环境变量 MCP_API_TOKEN 一致", text: Binding(
                        get: { store.settings.mcpAuthToken },
                        set: { store.settings.mcpAuthToken = $0; store.save() }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                }

                Toggle("记账后自动双向同步", isOn: Binding(
                    get: { store.settings.mcpAutoSync },
                    set: { store.settings.mcpAutoSync = $0; store.save() }
                ))

                Button {
                    Task { await store.syncWithMCPServer(silent: false) }
                } label: {
                    HStack {
                        Text("立即双向同步")
                        Spacer()
                        if store.isSyncingMCP {
                            ProgressView()
                        } else if let d = store.settings.mcpLastSyncedAt {
                            Text("上次：\(store.formattedMonthDay(d))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Personal Agent 接入地址") {
                VStack(alignment: .leading, spacing: 6) {
                    Text(mcpEndpointPreview)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                    Text("项目仓库中的 mcp-server/ 目录已内置免费 Cloudflare Workers + KV 服务端代码（每日 10 万次免费额度），部署后即可让 Claude / Antigravity / Cursor 等个人 Agent 直接查询或记录你的日常消费。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)

                Button("复制 MCP 地址") {
                    UIPasteboard.general.string = mcpEndpointPreview
                    store.showToast("已复制 MCP 端点地址")
                }
            }
        }
        .navigationTitle("MCP / Agent 同步")
    }
}

// MARK: - 6. Exchange Rates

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
                            Text("上次更新：\(store.formattedMonthDay(store.ratesUpdatedAt))").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if store.isRefreshingRates { ProgressView() }
                        else { Image(systemName: "arrow.clockwise").foregroundStyle(AppTheme.budgetAccent) }
                    }
                }
            }

            Section("1 单位折合人民币（法币 · 点击可手动微调）") {
                ForEach(CurrencyCode.fiatCases.filter { $0 != .cny }) { cur in rateRow(cur) }
            }

            Section("虚拟币（1 单位折合人民币）") {
                ForEach(CurrencyCode.cryptoCases) { cur in rateRow(cur) }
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
                Text("\(cur.chineseName) \(cur.rawValue)").foregroundStyle(.primary)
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

// MARK: - 7. Data Management (NO prefilled sample data seeder per Notion!)

struct DataManagementSettingsView: View {
    @Environment(LedgerStore.self) private var store
    @State private var showCSVImport: Bool = false
    @State private var showExporter: Bool = false
    @State private var showImporter: Bool = false
    @State private var showClearAlert: Bool = false
    @State private var exportDoc: LedgerJSONDocument = LedgerJSONDocument(data: Data())

    var body: some View {
        List {
            Section("第三方账单导入") {
                Button {
                    showCSVImport = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(AppTheme.incomeGreen)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("导入微信 / 支付宝账单 (CSV)").foregroundStyle(.primary)
                            Text("自动识别编码、去重、匹配官方品牌图标与分类，导入前可预览").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                }
            }

            Section("账本备份") {
                Button {
                    if let data = store.exportJSONData() {
                        exportDoc = LedgerJSONDocument(data: data)
                        showExporter = true
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("导出数据").foregroundStyle(.primary)
                        Text("存成一个 JSON 文件，换手机或备份随时导回").font(.caption).foregroundStyle(.secondary)
                    }
                }

                Button { showImporter = true } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("导入数据").foregroundStyle(.primary)
                        Text("选一个之前导出的 JSON 文件，会替换当前全部数据").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Button(role: .destructive) { showClearAlert = true } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("清空全部数据")
                        Text("删除当前所有流水、账户和周期账单，恢复空白状态").font(.caption).foregroundStyle(.secondary)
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
            if case .success = result { store.showToast("已成功导出 JSON 备份文件") }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) { _ = store.importJSONData(data) }
            }
        }
        .sheet(isPresented: $showCSVImport) {
            CSVImportSheet()
        }
        .alert("清空全部数据？", isPresented: $showClearAlert) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) { store.clearAllDataToEmpty() }
        } message: {
            Text("会删除所有流水、账户和周期账单，设置和汇率保留。")
        }
    }
}

// MARK: - 8. Appearance Settings

struct AppearanceSettingsView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        Image(systemName: "sun.max.trianglebadge.exclamationmark").font(.system(size: 18))
                        Text("深色模式").font(.system(size: 17, weight: .bold))
                    }
                    Text("选「跟随系统」时，手机切到深色，记账也跟着变")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)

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

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "eye.slash").font(.system(size: 18)).padding(.top, 2)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("藏起全部金额").font(.system(size: 16, weight: .bold))
                        Text("所有页面的金额都换成 ••••，给别人看手机时用。概览「本月支出」旁边的眼睛也能一键开关")
                            .font(.system(size: 12.5)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.settings.hideAllAmounts },
                        set: { store.settings.hideAllAmounts = $0; store.save() }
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
        case .light: miniMockup(isDark: false)
        case .dark: miniMockup(isDark: true)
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
                    startPoint: .top, endPoint: .bottom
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

// MARK: - 9. About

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
                    Text("记账").font(.system(size: 24, weight: .black, design: .rounded))
                    Text("版本 1.2.0 · iOS 26 Liquid Glass 原生版").font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }

            Section("v1.2 实用性与可读性升级") {
                Label("DeepSeek V4.1 Flash 原生多模态看图 + 一句话连记多笔", systemImage: "sparkles")
                Label("微信 / 支付宝 CSV 账单预览去重一键导入", systemImage: "doc.text.magnifyingglass")
                Label("iOS 26 液态玻璃桌面小组件（快速记账 + 预算余量）", systemImage: "rectangle.3.group")
                Label("全站点击流水直接编辑 + 中文日期与时分轮盘", systemImage: "clock.badge.checkmark")
                Label("日历分层热力数字 + 精致微撕等高票根 + 钱包直显余额", systemImage: "calendar")
            }
        }
        .navigationTitle("关于")
        .navigationBarTitleDisplayMode(.inline)
    }
}
