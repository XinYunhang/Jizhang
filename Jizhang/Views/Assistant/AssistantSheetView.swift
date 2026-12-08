import SwiftUI

struct AssistantSheetView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var inputText: String = ""

    private let quickPrompts = [
        "这个月花了多少?",
        "预算还剩多少?",
        "钱都花在哪儿了?",
        "周期账单和缺口情况?",
        "咖啡花了多少?",
    ]

    private var modeSubtitle: String {
        if store.settings.useGeminiAssistant && store.settings.networkEnabled && !store.settings.geminiAPIKey.isEmpty {
            return "Gemini 联网问答 · \(store.settings.geminiModelID)"
        }
        return "本机问答 · 不联网"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 14) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.primaryInk(colorScheme))
                        .frame(width: 42, height: 42)
                }
                .glassEffect(.regular.interactive(), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("助手")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                    Text(modeSubtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.secondaryInk(colorScheme))
                }

                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 10)

            // Conversation stream
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(store.assistantMessages) { msg in
                            HStack {
                                if msg.isUser { Spacer(minLength: 48) }
                                Text(msg.text)
                                    .font(.system(size: 15))
                                    .lineSpacing(4)
                                    .foregroundStyle(msg.isUser ? (colorScheme == .dark ? .black : .white) : AppTheme.primaryInk(colorScheme))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .fill(msg.isUser ? AppTheme.primaryInk(colorScheme) : AppTheme.cardSurface(colorScheme))
                                    )
                                    .shadow(color: .black.opacity(0.04), radius: 5, y: 2)
                                if !msg.isUser { Spacer(minLength: 36) }
                            }
                            .id(msg.id)
                        }

                        if store.isAssistantLoading {
                            HStack {
                                HStack(spacing: 8) {
                                    ProgressView()
                                    Text("正在翻看账本...")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 18).fill(AppTheme.cardSurface(colorScheme)))
                                Spacer()
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                }
                .onChange(of: store.assistantMessages.count) { _, _ in
                    if let last = store.assistantMessages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            // Quick Prompt Chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickPrompts, id: \.self) { q in
                        Button {
                            Task { await store.askAssistant(q) }
                        } label: {
                            Text(q)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(AppTheme.primaryInk(colorScheme))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(Capsule().fill(AppTheme.cardSurface(colorScheme)))
                                .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
            }

            // Input Bar
            HStack(spacing: 10) {
                TextField("问问你的账本...", text: $inputText)
                    .font(.system(size: 15))
                    .padding(.horizontal, 16)
                    .frame(height: 48)
                    .background(Capsule().fill(AppTheme.cardSurface(colorScheme)))
                    .submitLabel(.send)
                    .onSubmit { send() }

                Button {
                    send()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(colorScheme == .dark ? .black : .white)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(AppTheme.primaryInk(colorScheme)))
                }
                .buttonStyle(.plain)
                .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 16)
            .padding(.top, 4)
        }
        .background(AppTheme.pageBackground(colorScheme))
    }

    private func send() {
        let q = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        inputText = ""
        Task { await store.askAssistant(q) }
    }
}
