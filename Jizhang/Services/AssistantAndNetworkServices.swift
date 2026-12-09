import Foundation
import UIKit
import Vision
import UserNotifications

// MARK: - Local Offline Ledger Assistant

enum LocalAssistantEngine {
    static func answer(question: String, store: LedgerStore) -> String {
        let q = question.lowercased()
        let now = Date()
        let cal = Calendar.current
        let monthNum = cal.component(.month, from: now)

        let spent = store.monthlyExpense(for: now)
        let income = store.monthlyIncome(for: now)
        let net = income - spent
        let count = store.monthlyTransactionCount(for: now)
        let rem = store.remainingRecurringTotal(inMonthOf: now)
        let budget = store.budgetMetrics(for: now)

        if q.contains("预算") || q.contains("还能花") || q.contains("剩多少") {
            let pct = Int((budget.ratio * 100).rounded())
            return """
            \(monthNum)月预算 \(store.formatAmount(store.settings.monthlyBudget, forceVisible: true))，已花 \(pct)%（\(store.formatAmount(budget.spent, forceVisible: true))）。
            目前还剩 \(store.formatAmount(budget.remaining, forceVisible: true))，平均每天可花 \(store.formatAmount(budget.dailyAllowance, forceVisible: true))。
            月底前还有 \(rem.count) 笔周期账单待扣，合计约 \(store.formatAmount(rem.amount, forceVisible: true))。
            """
        }

        if q.contains("花在哪") || q.contains("分类") || q.contains("最多") || q.contains("排行") {
            let cats = store.categoryBreakdown(for: now, isYearly: false).prefix(4)
            if cats.isEmpty { return "\(monthNum)月暂时还没有支出记录。" }
            let lines = cats.map { item in
                "· \(item.category.name)：\(store.formatAmount(item.amount, forceVisible: true))（\(Int((item.percentage * 100).rounded()))%，\(item.count) 笔）"
            }.joined(separator: "\n")
            return "\(monthNum)月主要花在这些分类：\n\(lines)"
        }

        if q.contains("订阅") || q.contains("周期") || q.contains("账单") || q.contains("缺口") {
            let active = store.activeRecurringBills
            let shortfall = store.allAccountShortfalls()
            var msg = "当前共有 \(active.count) 个在扣周期账单，折合每月固定支出约 \(store.formatAmount(store.monthlyFixedRecurringTotal, forceVisible: true))（一年约 \(store.formatAmount(store.monthlyFixedRecurringTotal * 12, forceVisible: true))）。"
            if !shortfall.shortAccounts.isEmpty {
                let names = shortfall.shortAccounts.map(\.account.name).joined(separator: "、")
                msg += "\n注意：\(names) 余额不足以覆盖后续扣款，总缺口约 \(store.formatAmount(shortfall.totalGapBase, forceVisible: true))。"
            } else {
                msg += "\n所有绑卡账户余额均充足。"
            }
            return msg
        }

        if q.contains("资产") || q.contains("钱包") || q.contains("余额") {
            if store.accounts.isEmpty { return "目前还没有添加账户，先去「钱包」页面添加你的第一张卡吧。" }
            let nw = store.netWorth(in: store.settings.baseCurrency)
            let accLines = store.accounts.prefix(5).map {
                "· \($0.name)：\(store.formatAmount($0.balance, currency: $0.currency, forceVisible: true))"
            }.joined(separator: "\n")
            return "当前净资产 \(store.formatAmount(nw, forceVisible: true))（共 \(store.accounts.count) 个账户）：\n\(accLines)"
        }

        let keywordMatches = store.transactions.filter { tx in
            let hay = "\(tx.title) \(tx.merchantName ?? "") \(tx.note) \(store.category(for: tx.categoryID).name)".lowercased()
            let tokens = ["咖啡", "外卖", "地铁", "打车", "瑞幸", "星巴克", "山姆", "海底捞", "盒马", "美团", "淘宝", "claude", "chatgpt", "餐饮", "购物"]
            for tok in tokens where q.contains(tok) {
                if hay.contains(tok) { return true }
            }
            return false
        }

        if !keywordMatches.isEmpty {
            let total = keywordMatches.reduce(0) { $0 + store.toBase($1.amount, currency: $1.currency) }
            return "在账本里找到 \(keywordMatches.count) 笔相关记录，累计 \(store.formatAmount(total, forceVisible: true))。最近一笔是「\(keywordMatches[0].title)」\(store.formatAmount(keywordMatches[0].amount, currency: keywordMatches[0].currency, forceVisible: true))。"
        }

        return """
        \(monthNum)月已记 \(count) 笔：支出 \(store.formatAmount(spent, forceVisible: true))，收入 \(store.formatAmount(income, forceVisible: true))，净收益 \(store.formatAmount(net, forceVisible: true))。
        月底前还有 \(rem.count) 个周期账单，约 \(store.formatAmount(rem.amount, forceVisible: true))。
        """
    }

    static func ledgerSummaryContext(store: LedgerStore) -> String {
        let now = Date()
        let cats = store.categoryBreakdown(for: now, isYearly: false)
            .prefix(6)
            .map { "\($0.category.name): \(String(format: "%.2f", $0.amount))" }
            .joined(separator: ", ")
        let bills = store.activeRecurringBills
            .prefix(10)
            .map { "\($0.name)(\($0.currency.symbol)\($0.amount)/\($0.cycle.rawValue))" }
            .joined(separator: ", ")
        return """
        本位币: \(store.settings.baseCurrency.rawValue)
        本月支出: \(String(format: "%.2f", store.monthlyExpense(for: now)))
        本月收入: \(String(format: "%.2f", store.monthlyIncome(for: now)))
        月度预算: \(String(format: "%.2f", store.settings.monthlyBudget))
        净资产: \(String(format: "%.2f", store.netWorth(in: store.settings.baseCurrency)))
        分类支出: \(cats)
        在扣周期账单: \(bills)
        """
    }
}

// MARK: - AI Assistant Client (Default: DeepSeek API + OpenAI Compatible + Gemini)

enum AIAssistantClient {
    static func models(for provider: AIProviderKind) -> [(id: String, name: String, desc: String)] {
        switch provider {
        case .deepseek:
            return [
                ("deepseek-chat", "DeepSeek V3 (deepseek-chat)", "默认推荐：响应快、中文账单理解精准、成本极低"),
                ("deepseek-reasoner", "DeepSeek R1 (deepseek-reasoner)", "深度推理：适合复杂消费趋势分析与规划"),
            ]
        case .openaiCompatible:
            return [
                ("gpt-4o-mini", "GPT-4o Mini", "支持原生视觉与文本，速度快"),
                ("gpt-4o", "GPT-4o", "高精度多模态识图与问答"),
                ("qwen-vl-max", "Qwen-VL Max (通义千问视觉)", "中文小票截图识图极强"),
            ]
        case .gemini:
            return [
                ("gemini-2.5-flash", "Gemini 2.5 Flash", "原生多模态识图，速度极快"),
                ("gemini-2.5-pro", "Gemini 2.5 Pro", "高精度分析与识图"),
            ]
        }
    }

    static func askChat(settings: AppSettings, ledgerContext: String, question: String) async -> String {
        let key = settings.aiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return "尚未配置 API Key，请先在「设置 -> AI 助手」填写 DeepSeek API Key。" }

        let systemPrompt = "你是用户的私人记账助手，请仅基于下面提供的脱敏账本摘要，用简洁自然的中文回答问题，不要编造不存在的数据。\n\n\(ledgerContext)"

        switch settings.aiProvider {
        case .deepseek, .openaiCompatible:
            return await callOpenAICompatible(
                baseURL: settings.aiBaseURL.isEmpty ? settings.aiProvider.defaultBaseURL : settings.aiBaseURL,
                apiKey: key,
                model: settings.aiModelID,
                systemPrompt: systemPrompt,
                userPrompt: question,
                jsonMode: false
            )
        case .gemini:
            return await callGemini(
                apiKey: key,
                model: settings.aiModelID,
                prompt: "\(systemPrompt)\n\n用户问题：\(question)"
            )
        }
    }

    static func callOpenAICompatible(
        baseURL: String,
        apiKey: String,
        model: String,
        systemPrompt: String,
        userPrompt: String,
        jsonMode: Bool
    ) async -> String {
        var cleanBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanBase.hasSuffix("/") { cleanBase.removeLast() }
        let endpoint = cleanBase.hasSuffix("/v1") ? "\(cleanBase)/chat/completions" : "\(cleanBase)/v1/chat/completions"
        guard let url = URL(string: endpoint) else { return "API 地址无效：\(endpoint)" }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 25

        var payload: [String: Any] = [
            "model": model,
            "temperature": jsonMode ? 0.1 : 0.4,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userPrompt],
            ],
        ]
        if jsonMode {
            payload["response_format"] = ["type": "json_object"]
        }

        guard let body = try? JSONSerialization.data(withJSONObject: payload) else {
            return "请求序列化失败。"
        }
        request.httpBody = body

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                let errTxt = String(data: data, encoding: .utf8) ?? ""
                return "AI 接口返回异常（HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0)）：\(errTxt.prefix(120))"
            }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let choices = json["choices"] as? [[String: Any]],
               let message = choices.first?["message"] as? [String: Any],
               let content = message["content"] as? String {
                return content.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return "未解析到有效回答。"
        } catch {
            return "网络请求失败：\(error.localizedDescription)"
        }
    }

    private static func callGemini(apiKey: String, model: String, prompt: String) async -> String {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(apiKey)") else {
            return "Gemini API 地址无效。"
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 25

        let payload: [String: Any] = [
            "contents": [["role": "user", "parts": [["text": prompt]]]]
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return "请求序列化失败。" }
        request.httpBody = body

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return "Gemini 接口返回异常，请检查 API Key 或网络。"
            }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let candidates = json["candidates"] as? [[String: Any]],
               let content = candidates.first?["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]],
               let text = parts.first?["text"] as? String {
                return text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return "未解析到有效回答。"
        } catch {
            return "网络请求失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - AI Receipt Vision OCR + DeepSeek Structured Extraction

enum ReceiptScannerService {
    /// Step 1: Apple Native On-Device Vision OCR (Chinese + English, accurate, <0.2s)
    static func recognizeText(from image: UIImage) async -> String {
        guard let cgImage = image.cgImage else { return "" }
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { req, _ in
                let observations = (req.results as? [VNRecognizedTextObservation]) ?? []
                let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["zh-Hans", "en-US"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: "")
                }
            }
        }
    }

    /// Step 2: Parse OCR text with DeepSeek API (default) or smart offline fallback
    static func parseReceipt(image: UIImage, snapshot: LedgerSnapshot) async -> ParsedReceiptResult {
        let ocrText = await recognizeText(from: image)
        let settings = snapshot.settings
        let apiKey = settings.aiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)

        // Try DeepSeek / AI structured JSON extraction first when API key is present & network enabled
        if settings.networkEnabled && !apiKey.isEmpty && !ocrText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let categoriesDesc = snapshot.categories.map { "\($0.id):\($0.name)(\($0.kind.rawValue))" }.joined(separator: ", ")
            let accountsDesc = snapshot.accounts.map { $0.name }.joined(separator: ", ")
            let todayStr = Self.ymdString(Date())

            let sys = """
            你是精准的中文记账识图解析引擎。根据提供的支付截图或消费小票 OCR 文本，提取出单笔账单信息并严格输出一个 JSON 对象，不要输出任何 markdown 或多余文字。
            JSON 字段要求：
            - kind: "expense" 或 "income"
            - amount: 数字（正数金额，单位元）
            - currency: "CNY" | "USD" | "EUR" | "HKD" | "JPY" | "GBP" | "TRY"
            - title: 简短消费标题（如"瑞幸咖啡"、"午饭"、"地铁"）
            - merchant: 商户名（可为 null）
            - categoryID: 从以下分类 id 中选最匹配的一个：\(categoriesDesc)
            - accountName: 尽量匹配用户已有账户：[\(accountsDesc)]，或识别支付方式（微信/支付宝/招商银行等）
            - date: "YYYY-MM-DD" 格式（未识别到日期时用今天 \(todayStr)）
            - note: 简短备注（可为空字符串）
            """

            let rawReply: String
            switch settings.aiProvider {
            case .deepseek, .openaiCompatible:
                rawReply = await AIAssistantClient.callOpenAICompatible(
                    baseURL: settings.aiBaseURL.isEmpty ? settings.aiProvider.defaultBaseURL : settings.aiBaseURL,
                    apiKey: apiKey,
                    model: settings.aiModelID,
                    systemPrompt: sys,
                    userPrompt: "OCR 文本如下：\n\(ocrText)",
                    jsonMode: true
                )
            case .gemini:
                rawReply = await AIAssistantClient.askChat(
                    settings: settings,
                    ledgerContext: sys,
                    question: "OCR 文本如下：\n\(ocrText)"
                )
            }

            if let parsed = decodeJSONReceipt(rawReply, ocrText: ocrText, snapshot: snapshot) {
                return parsed
            }
        }

        // Offline local parser fallback (works even without API Key or offline!)
        return parseOffline(ocrText: ocrText, snapshot: snapshot)
    }

    private static func decodeJSONReceipt(_ raw: String, ocrText: String, snapshot: LedgerSnapshot) -> ParsedReceiptResult? {
        // Strip markdown code fences if present
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}") {
            cleaned = String(cleaned[start...end])
        }
        guard let data = cleaned.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let amt: Double
        if let n = dict["amount"] as? Double { amt = abs(n) }
        else if let s = dict["amount"] as? String, let d = Double(s) { amt = abs(d) }
        else { return nil }

        guard amt > 0 else { return nil }

        let kindStr = (dict["kind"] as? String ?? "expense").lowercased()
        let kind: TransactionKind = kindStr == "income" ? .income : .expense
        let curStr = (dict["currency"] as? String ?? "CNY").uppercased()
        let currency = CurrencyCode(rawValue: curStr) ?? snapshot.settings.baseCurrency
        let title = (dict["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "识图记账"
        let merchant = dict["merchant"] as? String
        let rawCat = dict["categoryID"] as? String ?? (kind == .income ? "salary" : "food")
        let catID = snapshot.categories.contains(where: { $0.id == rawCat }) ? rawCat : (kind == .income ? "salary" : "food")
        let accHint = (dict["accountName"] as? String ?? "").lowercased()
        let matchedAccount = matchAccount(hint: accHint, in: snapshot.accounts)
        let matchedBrand = matchBrandID(text: "\(title) \(merchant ?? "") \(ocrText)")
        let date = parseYMD(dict["date"] as? String) ?? Calendar.current.startOfDay(for: Date())
        let note = dict["note"] as? String ?? ""

        return ParsedReceiptResult(
            kind: kind,
            amount: amt,
            currency: currency,
            title: title.isEmpty ? "识图记账" : title,
            merchantName: merchant,
            categoryID: catID,
            accountID: matchedAccount?.id,
            brandID: matchedBrand,
            date: date,
            note: note,
            rawOCRText: ocrText,
            usedAI: true
        )
    }

    private static func parseOffline(ocrText: String, snapshot: LedgerSnapshot) -> ParsedReceiptResult {
        let lower = ocrText.lowercased()
        let isIncome = lower.contains("收款") || lower.contains("转入") || lower.contains("退款") || lower.contains("工资") || lower.contains("+¥")
        let kind: TransactionKind = isIncome ? .income : .expense

        // Extract most likely monetary amount (prefer numbers next to ¥ / ￥ / - / 实付 / 合计)
        let amount = extractBestAmount(from: ocrText) ?? 0
        let brandID = matchBrandID(text: ocrText)
        let merchant = BrandCatalog.commonMerchants.first(where: { $0.brandID == brandID })?.name
            ?? BrandCatalog.item(for: brandID)?.name

        let categoryID: String
        if isIncome {
            categoryID = lower.contains("退款") ? "refund" : "salary"
        } else if let m = BrandCatalog.commonMerchants.first(where: { $0.brandID == brandID }) {
            categoryID = m.categoryID
        } else if lower.contains("咖啡") || lower.contains("奶茶") || lower.contains("茶") {
            categoryID = "coffee"
        } else if lower.contains("地铁") || lower.contains("打车") || lower.contains("滴滴") || lower.contains("公交") {
            categoryID = "traffic"
        } else if lower.contains("餐") || lower.contains("饭") || lower.contains("外卖") || lower.contains("烧烤") {
            categoryID = "food"
        } else if lower.contains("淘宝") || lower.contains("京东") || lower.contains("拼多多") {
            categoryID = "shop"
        } else {
            categoryID = "food"
        }

        let matchedAcc = matchAccount(hint: lower, in: snapshot.accounts)
        let title = merchant ?? (isIncome ? "识图收入" : (snapshot.categories.first(where: { $0.id == categoryID })?.name ?? "识图消费"))

        return ParsedReceiptResult(
            kind: kind,
            amount: amount,
            currency: snapshot.settings.baseCurrency,
            title: title,
            merchantName: merchant,
            categoryID: categoryID,
            accountID: matchedAcc?.id,
            brandID: brandID,
            date: Calendar.current.startOfDay(for: Date()),
            note: "本地识图",
            rawOCRText: ocrText,
            usedAI: false
        )
    }

    private static func extractBestAmount(from text: String) -> Double? {
        let patterns = [
            #"(?:实付|合计|总计|支付成功|付款金额|交易金额|金额)[^\d]{0,6}(\d+(?:\.\d{1,2})?)"#,
            #"[¥￥$-]\s*(\d+(?:\.\d{1,2})?)"#,
            #"(\d+\.\d{2})"#,
        ]
        for pat in patterns {
            if let regex = try? NSRegularExpression(pattern: pat, options: []) {
                let ns = text as NSString
                let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
                let vals = matches.compactMap { m -> Double? in
                    guard m.numberOfRanges > 1 else { return nil }
                    return Double(ns.substring(with: m.range(at: 1)))
                }.filter { $0 > 0 && $0 < 1_000_000 }
                if let best = vals.first { return best }
            }
        }
        return nil
    }

    private static func matchAccount(hint: String, in accounts: [Account]) -> Account? {
        if let exact = accounts.first(where: { hint.contains($0.name.lowercased()) }) { return exact }
        if hint.contains("微信") || hint.contains("零钱") {
            if let w = accounts.first(where: { $0.brandID == "wechat" || $0.name.contains("微信") }) { return w }
        }
        if hint.contains("支付宝") || hint.contains("花呗") || hint.contains("余额宝") {
            if let a = accounts.first(where: { $0.brandID == "alipay" || $0.name.contains("支付宝") }) { return a }
        }
        if hint.contains("招商") {
            if let c = accounts.first(where: { $0.brandID == "cmb" || $0.name.contains("招商") }) { return c }
        }
        return accounts.first
    }

    private static func matchBrandID(text: String) -> String? {
        let lower = text.lowercased()
        for m in BrandCatalog.commonMerchants {
            if lower.contains(m.name.lowercased()) || lower.contains(m.brandID) { return m.brandID }
        }
        for b in BrandCatalog.allSubscriptionBrands {
            if lower.contains(b.name.lowercased()) || lower.contains(b.id) { return b.id }
        }
        return nil
    }

    private static func ymdString(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: date)
    }

    private static func parseYMD(_ str: String?) -> Date? {
        guard let str else { return nil }
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: str)
    }
}

// MARK: - Free Cloudflare Workers MCP Sync Service

enum MCPCloudSyncService {
    static func sync(localSnapshot: LedgerSnapshot, serverURL: String, token: String) async -> Result<LedgerSnapshot, Error> {
        var cleanURL = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanURL.hasSuffix("/") { cleanURL.removeLast() }
        guard let url = URL(string: "\(cleanURL)/sync") else {
            return .failure(NSError(domain: "MCP", code: -1, userInfo: [NSLocalizedDescriptionKey: "MCP 服务器地址无效"]))
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            req.setValue("Bearer \(token.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")
        }
        req.timeoutInterval = 20

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let body = try? encoder.encode(localSnapshot) else {
            return .failure(NSError(domain: "MCP", code: -2, userInfo: [NSLocalizedDescriptionKey: "数据编码失败"]))
        }
        req.httpBody = body

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                return .failure(NSError(domain: "MCP", code: code, userInfo: [NSLocalizedDescriptionKey: "同步失败 (HTTP \(code))，请检查 URL 与 Token"]))
            }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            if let merged = try? decoder.decode(LedgerSnapshot.self, from: data) {
                return .success(merged)
            }
            return .success(localSnapshot)
        } catch {
            return .failure(error)
        }
    }
}

// MARK: - Exchange Rate Service

enum ExchangeRateService {
    static func fetchLatestRatesToCNY(fallback: [String: Double]) async -> [String: Double] {
        var result = fallback
        if let url = URL(string: "https://open.er-api.com/v6/latest/CNY") {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let rates = json["rates"] as? [String: Double] {
                    for code in CurrencyCode.fiatCases where code != .cny {
                        if let cnyToCode = rates[code.rawValue], cnyToCode > 0 {
                            result[code.rawValue] = 1.0 / cnyToCode
                        }
                    }
                    if let usdRate = result["USD"] {
                        result["USDT"] = usdRate
                        result["USDC"] = usdRate
                    }
                }
            } catch {}
        }
        if let cryptoURL = URL(string: "https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum,solana,binancecoin&vs_currencies=cny") {
            do {
                let (data, _) = try await URLSession.shared.data(from: cryptoURL)
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Double]] {
                    if let v = json["bitcoin"]?["cny"] { result["BTC"] = v }
                    if let v = json["ethereum"]?["cny"] { result["ETH"] = v }
                    if let v = json["solana"]?["cny"] { result["SOL"] = v }
                    if let v = json["binancecoin"]?["cny"] { result["BNB"] = v }
                }
            } catch {}
        }
        return result
    }
}

// MARK: - Local Notification Service

enum NotificationService {
    static func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            return false
        }
    }

    static func rescheduleAll(bills: [RecurringBill], settings: AppSettings) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard settings.reminderEnabled else { return }

        let cal = Calendar.current
        for bill in bills where bill.status == .active {
            guard let triggerDay = cal.date(byAdding: .day, value: -bill.remindDaysBefore, to: bill.nextDueDate) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: triggerDay)
            comps.hour = settings.reminderHour
            comps.minute = settings.reminderMinute

            let content = UNMutableNotificationContent()
            content.title = "账单扣款提醒：\(bill.name)"
            let daysText = bill.remindDaysBefore == 0 ? "今天" : "\(bill.remindDaysBefore) 天后"
            content.body = "\(daysText)将扣款 \(bill.currency.symbol)\(String(format: "%.2f", bill.amount))，请确保付款账户余额充足。"
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: "bill_\(bill.id.uuidString)", content: content, trigger: trigger))
        }
    }

    static func sendTestNotification(sampleBill: RecurringBill?) {
        Task {
            _ = await requestAuthorization()
            let content = UNMutableNotificationContent()
            if let bill = sampleBill {
                content.title = "明天扣 \(bill.name) · 测试通知"
                content.body = "\(bill.currency.symbol)\(String(format: "%.2f", bill.amount)) · 请检查扣款账户余额是否充足"
            } else {
                content.title = "记账 · 账单提醒测试"
                content.body = "通知权限已正常开启，周期账单到期前会准时提醒你。"
            }
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)
            try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "test_\(UUID().uuidString)", content: content, trigger: trigger))
        }
    }
}
