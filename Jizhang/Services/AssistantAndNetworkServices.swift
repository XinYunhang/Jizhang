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

// MARK: - AI Assistant Client (Default: DeepSeek V4.1 Flash `deepseek-flash` with Native Vision!)

enum AIAssistantClient {
    static func models(for provider: AIProviderKind) -> [(id: String, name: String, desc: String)] {
        switch provider {
        case .deepseek:
            return [
                ("deepseek-flash", "DeepSeek V4.1 Flash (deepseek-flash)", "默认推荐：原生多模态看图识账、1M 上下文、速度极快"),
                ("deepseek-chat", "DeepSeek Chat", "通用对话模型"),
                ("deepseek-reasoner", "DeepSeek Reasoner", "深度推理，适合复杂财务复盘分析"),
            ]
        case .openaiCompatible:
            return [
                ("gpt-4o-mini", "GPT-4o Mini", "支持原生视觉与文本，速度快"),
                ("gpt-4o", "GPT-4o", "高精度多模态识图与问答"),
                ("qwen-vl-max", "Qwen-VL Max (通义千问视觉)", "中文小票截图识图强"),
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
        guard !key.isEmpty else { return "尚未配置 API Key，请先在「设置 -> AI 助手与识图」填写 DeepSeek API Key。" }

        let systemPrompt = "你是用户的私人记账助手，请仅基于下面提供的脱敏账本摘要，用简洁自然的中文回答问题，不要编造不存在的数据。\n\n\(ledgerContext)"

        switch settings.aiProvider {
        case .deepseek, .openaiCompatible:
            return await callOpenAICompatible(
                baseURL: settings.aiBaseURL.isEmpty ? settings.aiProvider.defaultBaseURL : settings.aiBaseURL,
                apiKey: key,
                model: settings.aiModelID,
                systemPrompt: systemPrompt,
                userPrompt: question,
                imageDataURL: nil,
                jsonMode: false
            )
        case .gemini:
            return await callGemini(
                apiKey: key,
                model: settings.aiModelID,
                prompt: "\(systemPrompt)\n\n用户问题：\(question)",
                jpegBase64: nil
            )
        }
    }

    static func callOpenAICompatible(
        baseURL: String,
        apiKey: String,
        model: String,
        systemPrompt: String,
        userPrompt: String,
        imageDataURL: String?,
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
        request.timeoutInterval = 30

        let userContent: Any
        if let imageDataURL {
            userContent = [
                ["type": "text", "text": userPrompt],
                ["type": "image_url", "image_url": ["url": imageDataURL]],
            ]
        } else {
            userContent = userPrompt
        }

        var payload: [String: Any] = [
            "model": model,
            "temperature": jsonMode ? 0.1 : 0.4,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userContent],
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

    static func callGemini(apiKey: String, model: String, prompt: String, jpegBase64: String?) async -> String {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(apiKey)") else {
            return "Gemini API 地址无效。"
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30

        var parts: [[String: Any]] = [["text": prompt]]
        if let jpegBase64 {
            parts.append(["inline_data": ["mime_type": "image/jpeg", "data": jpegBase64]])
        }
        let payload: [String: Any] = ["contents": [["role": "user", "parts": parts]]]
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
               let respParts = content["parts"] as? [[String: Any]],
               let text = respParts.first?["text"] as? String {
                return text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return "未解析到有效回答。"
        } catch {
            return "网络请求失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - DeepSeek V4.1 Flash Native Vision + Multi-Transaction Natural Language Parser

enum ReceiptScannerService {
    /// Resize image cleanly to max 1280px and JPEG compress for fast, low-cost DeepSeek V4.1 Flash vision calls
    static func compressToJPEGBase64(_ image: UIImage, maxSide: CGFloat = 1280) -> String? {
        let size = image.size
        let longest = max(size.width, size.height)
        let targetImage: UIImage
        if longest > maxSide && longest > 0 {
            let scale = maxSide / longest
            let newSize = CGSize(width: size.width * scale, height: size.height * scale)
            let renderer = UIGraphicsImageRenderer(size: newSize)
            targetImage = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: newSize)) }
        } else {
            targetImage = image
        }
        guard let jpegData = targetImage.jpegData(compressionQuality: 0.72) else { return nil }
        return jpegData.base64EncodedString()
    }

    /// Apple Native On-Device Vision OCR fallback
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
                do { try handler.perform([request]) } catch { continuation.resume(returning: "") }
            }
        }
    }

    /// Parse receipt/payment screenshot using DeepSeek V4.1 Flash (`deepseek-flash`) native Vision first,
    /// returning 1 or more transactions! Automatically falls back to Apple local Vision OCR if offline or no API Key.
    static func parseReceipts(image: UIImage, snapshot: LedgerSnapshot) async -> [ParsedReceiptResult] {
        let settings = snapshot.settings
        let apiKey = settings.aiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)

        if settings.networkEnabled && !apiKey.isEmpty, let b64 = compressToJPEGBase64(image) {
            let sys = buildStructuredExtractionPrompt(snapshot: snapshot, sourceDesc: "用户上传的支付截图或消费小票图片")
            let rawReply: String
            switch settings.aiProvider {
            case .deepseek, .openaiCompatible:
                rawReply = await AIAssistantClient.callOpenAICompatible(
                    baseURL: settings.aiBaseURL.isEmpty ? settings.aiProvider.defaultBaseURL : settings.aiBaseURL,
                    apiKey: apiKey,
                    model: settings.aiModelID,
                    systemPrompt: sys,
                    userPrompt: "请直接看图识别所有账单消费或收入记录，严格按 JSON 返回。",
                    imageDataURL: "data:image/jpeg;base64,\(b64)",
                    jsonMode: true
                )
            case .gemini:
                rawReply = await AIAssistantClient.callGemini(
                    apiKey: apiKey,
                    model: settings.aiModelID,
                    prompt: "\(sys)\n\n请直接看图识别所有账单记录，严格按 JSON 返回。",
                    jpegBase64: b64
                )
            }

            let parsedList = decodeJSONReceiptList(rawReply, fallbackText: "", snapshot: snapshot)
            if !parsedList.isEmpty {
                return parsedList
            }
        }

        // Fallback: Apple on-device Vision OCR + offline parser
        let ocrText = await recognizeText(from: image)
        let single = parseOffline(ocrText: ocrText, snapshot: snapshot)
        return single.amount > 0 ? [single] : []
    }

    /// Convenience single-result wrapper (used by Shortcuts & Quick Add sheet)
    static func parseReceipt(image: UIImage, snapshot: LedgerSnapshot) async -> ParsedReceiptResult {
        if let first = await parseReceipts(image: image, snapshot: snapshot).first {
            return first
        }
        return ParsedReceiptResult(
            kind: .expense, amount: 0, currency: snapshot.settings.baseCurrency,
            title: "未识别", merchantName: nil, categoryID: "food", accountID: snapshot.accounts.first?.id,
            brandID: nil, date: Date(), note: "", rawOCRText: "", usedAI: false
        )
    }

    /// Detect if a chat message is a bookkeeping entry (e.g. "早饭煎饼 12 微信，中午瑞幸 12.9 支付宝")
    static func looksLikeBookkeepingInput(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("多少") || trimmed.contains("?") || trimmed.contains("？") || trimmed.contains("分析") || trimmed.contains("怎么") {
            return false
        }
        let hasNumber = trimmed.range(of: #"\d+(?:\.\d{1,2})?"#, options: .regularExpression) != nil
        return hasNumber && trimmed.count >= 3
    }

    /// Parse natural language sentence into 1 or MULTIPLE transactions using DeepSeek V4.1 Flash (or offline split)
    static func parseNaturalLanguageTransactions(text: String, snapshot: LedgerSnapshot) async -> [ParsedReceiptResult] {
        let settings = snapshot.settings
        let apiKey = settings.aiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)

        if settings.networkEnabled && !apiKey.isEmpty {
            let sys = buildStructuredExtractionPrompt(snapshot: snapshot, sourceDesc: "用户口述的一句话记账文本（可能包含多笔消费或收入）")
            let rawReply: String
            switch settings.aiProvider {
            case .deepseek, .openaiCompatible:
                rawReply = await AIAssistantClient.callOpenAICompatible(
                    baseURL: settings.aiBaseURL.isEmpty ? settings.aiProvider.defaultBaseURL : settings.aiBaseURL,
                    apiKey: apiKey,
                    model: settings.aiModelID,
                    systemPrompt: sys,
                    userPrompt: "请把下面这句话拆分成逐笔账单 JSON：\n\(text)",
                    imageDataURL: nil,
                    jsonMode: true
                )
            case .gemini:
                rawReply = await AIAssistantClient.callGemini(
                    apiKey: apiKey,
                    model: settings.aiModelID,
                    prompt: "\(sys)\n\n请拆分这句话：\n\(text)",
                    jpegBase64: nil
                )
            }
            let list = decodeJSONReceiptList(rawReply, fallbackText: text, snapshot: snapshot)
            if !list.isEmpty { return list }
        }

        // Offline multi-clause fallback (splits by Chinese/English comma, semicolon, newline)
        let clauses = text.components(separatedBy: CharacterSet(charactersIn: "，,;；。\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var out: [ParsedReceiptResult] = []
        for clause in clauses {
            let item = parseOffline(ocrText: clause, snapshot: snapshot)
            if item.amount > 0 { out.append(item) }
        }
        return out
    }

    private static func buildStructuredExtractionPrompt(snapshot: LedgerSnapshot, sourceDesc: String) -> String {
        let categoriesDesc = snapshot.categories.map { "\($0.id):\($0.name)(\($0.kind.rawValue))" }.joined(separator: ", ")
        let accountsDesc = snapshot.accounts.map { $0.name }.joined(separator: ", ")
        let nowStr = Self.ymdhmString(Date())
        return """
        你是精准的中文记账识别引擎。根据\(sourceDesc)，提取其中所有消费或收入条目，严格输出一个 JSON 对象，不要输出 markdown 代码块：
        {
          "items": [
            {
              "kind": "expense" 或 "income",
              "amount": 数字（正数实付金额）,
              "currency": "CNY" | "USD" | "EUR" | "HKD" | "JPY" | "GBP" | "TRY",
              "title": "简短标题（如 瑞幸咖啡、早饭煎饼）",
              "merchant": "商户名或 null",
              "categoryID": "从以下 id 中选最匹配的：\(categoriesDesc)",
              "accountName": "优先匹配已有账户 [\(accountsDesc)]，否则填识别到的支付方式",
              "datetime": "YYYY-MM-DD HH:mm（未出现具体时间就用当前时间 \(nowStr)）",
              "note": "简短备注或空字符串"
            }
          ]
        }
        """
    }

    private static func decodeJSONReceiptList(_ raw: String, fallbackText: String, snapshot: LedgerSnapshot) -> [ParsedReceiptResult] {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}") {
            cleaned = String(cleaned[start...end])
        }
        guard let data = cleaned.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }

        let itemDicts: [[String: Any]]
        if let arr = root["items"] as? [[String: Any]] {
            itemDicts = arr
        } else if root["amount"] != nil {
            itemDicts = [root]
        } else {
            return []
        }

        return itemDicts.compactMap { dict in
            let amt: Double
            if let n = dict["amount"] as? Double { amt = abs(n) }
            else if let n = dict["amount"] as? Int { amt = abs(Double(n)) }
            else if let s = dict["amount"] as? String, let d = Double(s) { amt = abs(d) }
            else { return nil }
            guard amt > 0 else { return nil }

            let kindStr = (dict["kind"] as? String ?? "expense").lowercased()
            let kind: TransactionKind = kindStr == "income" ? .income : .expense
            let curStr = (dict["currency"] as? String ?? "CNY").uppercased()
            let currency = CurrencyCode(rawValue: curStr) ?? snapshot.settings.baseCurrency
            let title = (dict["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "AI 记账"
            let merchant = dict["merchant"] as? String
            let rawCat = dict["categoryID"] as? String ?? (kind == .income ? "salary" : "food")
            let catID = snapshot.categories.contains(where: { $0.id == rawCat }) ? rawCat : (kind == .income ? "salary" : "food")
            let accHint = (dict["accountName"] as? String ?? "").lowercased()
            let matchedAccount = matchAccount(hint: accHint, in: snapshot.accounts)
            let matchedBrand = matchBrandID(text: "\(title) \(merchant ?? "") \(fallbackText)")
            let dtStr = (dict["datetime"] as? String) ?? (dict["date"] as? String)
            let date = parseDateTime(dtStr) ?? Date()
            let note = dict["note"] as? String ?? ""

            return ParsedReceiptResult(
                kind: kind,
                amount: amt,
                currency: currency,
                title: title.isEmpty ? "AI 记账" : title,
                merchantName: merchant,
                categoryID: catID,
                accountID: matchedAccount?.id,
                brandID: matchedBrand,
                date: date,
                note: note,
                rawOCRText: fallbackText,
                usedAI: true
            )
        }
    }

    static func parseOffline(ocrText: String, snapshot: LedgerSnapshot) -> ParsedReceiptResult {
        let lower = ocrText.lowercased()
        let isIncome = lower.contains("收款") || lower.contains("转入") || lower.contains("退款") || lower.contains("工资") || lower.contains("+¥")
        let kind: TransactionKind = isIncome ? .income : .expense

        let amount = extractBestAmount(from: ocrText) ?? 0
        let brandID = matchBrandID(text: ocrText)
        let merchant = BrandCatalog.commonMerchants.first(where: { $0.brandID == brandID })?.name
            ?? BrandCatalog.item(for: brandID)?.name

        let categoryID = inferCategoryID(text: ocrText, isIncome: isIncome, brandID: brandID)
        let matchedAcc = matchAccount(hint: lower, in: snapshot.accounts)
        let cleanedTitle = merchant ?? extractShortTitle(from: ocrText, fallback: isIncome ? "收入" : (snapshot.categories.first(where: { $0.id == categoryID })?.name ?? "消费"))

        return ParsedReceiptResult(
            kind: kind,
            amount: amount,
            currency: snapshot.settings.baseCurrency,
            title: cleanedTitle,
            merchantName: merchant,
            categoryID: categoryID,
            accountID: matchedAcc?.id,
            brandID: brandID,
            date: Date(),
            note: "本地识别",
            rawOCRText: ocrText,
            usedAI: false
        )
    }

    static func inferCategoryID(text: String, isIncome: Bool, brandID: String?) -> String {
        let lower = text.lowercased()
        if isIncome {
            if lower.contains("退款") || lower.contains("退货") || lower.contains("报销") { return "refund" }
            if lower.contains("理财") || lower.contains("收益") || lower.contains("利息") { return "invest" }
            if lower.contains("奖") || lower.contains("红包") { return "bonus" }
            return "salary"
        }
        if let m = BrandCatalog.commonMerchants.first(where: { $0.brandID == brandID }) { return m.categoryID }
        if let b = BrandCatalog.item(for: brandID) { return b.defaultCategoryID }
        if lower.contains("咖啡") || lower.contains("奶茶") || lower.contains("茶") || lower.contains("饮") || lower.contains("瑞幸") || lower.contains("星巴克") { return "coffee" }
        if lower.contains("地铁") || lower.contains("打车") || lower.contains("滴滴") || lower.contains("公交") || lower.contains("高铁") || lower.contains("停车") || lower.contains("加油") { return "traffic" }
        if lower.contains("餐") || lower.contains("饭") || lower.contains("外卖") || lower.contains("烧烤") || lower.contains("火锅") || lower.contains("面") || lower.contains("早餐") || lower.contains("煎饼") { return "food" }
        if lower.contains("淘宝") || lower.contains("京东") || lower.contains("拼多多") || lower.contains("服装") || lower.contains("数码") { return "shop" }
        if lower.contains("超市") || lower.contains("便利店") || lower.contains("盒马") || lower.contains("山姆") || lower.contains("日用") { return "daily" }
        if lower.contains("房租") || lower.contains("水电") || lower.contains("物业") || lower.contains("燃气") { return "home" }
        if lower.contains("电影") || lower.contains("游戏") || lower.contains("k歌") || lower.contains("视频") { return "ent" }
        if lower.contains("话费") || lower.contains("宽带") || lower.contains("移动") || lower.contains("电信") || lower.contains("联通") { return "comm" }
        if lower.contains("医院") || lower.contains("药") || lower.contains("体检") { return "med" }
        if lower.contains("健身") || lower.contains("羽毛球") || lower.contains("游泳") { return "sport" }
        return "food"
    }

    private static func extractShortTitle(from clause: String, fallback: String) -> String {
        let stripped = clause
            .replacingOccurrences(of: #"\d+(?:\.\d{1,2})?"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "微信", with: "")
            .replacingOccurrences(of: "支付宝", with: "")
            .replacingOccurrences(of: "块钱", with: "")
            .replacingOccurrences(of: "块", with: "")
            .replacingOccurrences(of: "元", with: "")
            .replacingOccurrences(of: "花了", with: "")
            .replacingOccurrences(of: "花", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return stripped.isEmpty ? fallback : String(stripped.prefix(14))
    }

    private static func extractBestAmount(from text: String) -> Double? {
        let patterns = [
            #"(?:实付|合计|总计|支付成功|付款金额|交易金额|金额)[^\d]{0,6}(\d+(?:\.\d{1,2})?)"#,
            #"[¥￥$-]\s*(\d+(?:\.\d{1,2})?)"#,
            #"(\d+(?:\.\d{1,2})?)"#,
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

    static func matchAccount(hint: String, in accounts: [Account]) -> Account? {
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
        if hint.contains("工商") || hint.contains("工行") {
            if let c = accounts.first(where: { $0.brandID == "icbc" || $0.name.contains("工行") || $0.name.contains("工商") }) { return c }
        }
        return accounts.first
    }

    static func matchBrandID(text: String) -> String? {
        let lower = text.lowercased()
        for m in BrandCatalog.commonMerchants {
            if lower.contains(m.name.lowercased()) || lower.contains(m.brandID) { return m.brandID }
        }
        for b in BrandCatalog.allSubscriptionBrands {
            if lower.contains(b.name.lowercased()) || lower.contains(b.id) { return b.id }
        }
        return nil
    }

    private static func ymdhmString(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df.string(from: date)
    }

    private static func parseDateTime(_ str: String?) -> Date? {
        guard let str else { return nil }
        let formats = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm:ss", "yyyy/MM/dd HH:mm", "yyyy-MM-dd"]
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        for f in formats {
            df.dateFormat = f
            if let d = df.date(from: str) { return d }
        }
        return nil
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
