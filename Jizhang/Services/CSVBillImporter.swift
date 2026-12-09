import Foundation

enum CSVBillSource: String {
    case wechat = "微信支付"
    case alipay = "支付宝"
    case generic = "通用账单"

    var accountHint: String {
        switch self {
        case .wechat: return "微信"
        case .alipay: return "支付宝"
        case .generic: return ""
        }
    }

    var brandID: String? {
        switch self {
        case .wechat: return "wechat"
        case .alipay: return "alipay"
        case .generic: return nil
        }
    }
}

struct CSVImportPreview {
    let source: CSVBillSource
    let fileName: String
    let newRecords: [TransactionRecord]
    let duplicateCount: Int
    let skippedNonLedgerCount: Int

    var expenseCount: Int { newRecords.filter { $0.kind == .expense }.count }
    var incomeCount: Int { newRecords.filter { $0.kind == .income }.count }
    var totalExpense: Double { newRecords.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amount } }
    var totalIncome: Double { newRecords.filter { $0.kind == .income }.reduce(0) { $0 + $1.amount } }
}

enum CSVImportError: LocalizedError {
    case unreadableFile
    case unsupportedFormat
    case noValidRows

    var errorDescription: String? {
        switch self {
        case .unreadableFile:
            return "无法读取该 CSV 文件，请确认文件完整且有访问权限。"
        case .unsupportedFormat:
            return "未识别到微信或支付宝账单表头（需包含「交易时间」与「金额」列）。"
        case .noValidRows:
            return "文件中没有可导入的新增收支记录（可能均已导入或为不计收支项）。"
        }
    }
}

enum CSVBillImporter {

    static func parse(fileURL: URL, snapshot: LedgerSnapshot) throws -> CSVImportPreview {
        let accessed = fileURL.startAccessingSecurityScopedResource()
        defer { if accessed { fileURL.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: fileURL), !data.isEmpty else {
            throw CSVImportError.unreadableFile
        }

        guard let text = decodeChineseCSV(data) else {
            throw CSVImportError.unreadableFile
        }

        let rawLines = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")

        // Detect source from top preamble
        let preamble = rawLines.prefix(25).joined(separator: "\n")
        var source: CSVBillSource = .generic
        if preamble.contains("微信支付") {
            source = .wechat
        } else if preamble.contains("支付宝") {
            source = .alipay
        }

        // Locate header row (WeChat/Alipay put 10~24 metadata lines before the actual CSV header)
        var headerIndex: Int?
        var headerCols: [String] = []
        for idx in 0..<min(rawLines.count, 50) {
            let cols = parseCSVLine(rawLines[idx]).map { cleanCell($0) }
            if cols.contains(where: { $0.contains("交易时间") }) &&
                cols.contains(where: { $0.contains("金额") }) {
                headerIndex = idx
                headerCols = cols
                break
            }
        }

        guard let startIdx = headerIndex else {
            throw CSVImportError.unsupportedFormat
        }

        if source == .generic {
            if headerCols.contains(where: { $0.contains("金额(元)") }) {
                source = .wechat
            } else if headerCols.contains(where: { $0.contains("商品说明") || $0.contains("收/付款方式") }) {
                source = .alipay
            }
        }

        let timeIdx = headerCols.firstIndex(where: { $0.contains("交易时间") })
        let directionIdx = headerCols.firstIndex(where: { $0.contains("收/支") })
        let counterpartyIdx = headerCols.firstIndex(where: { $0.contains("交易对方") || $0.contains("商户") })
        let productIdx = headerCols.firstIndex(where: { $0 == "商品" || $0.contains("商品说明") })
        let amountIdx = headerCols.firstIndex(where: { $0.contains("金额") })
        let paymentIdx = headerCols.firstIndex(where: { $0.contains("支付方式") || $0.contains("收/付款方式") || $0.contains("付款方式") })
        let statusIdx = headerCols.firstIndex(where: { $0.contains("状态") })
        let catIdx = headerCols.firstIndex(where: { $0.contains("交易分类") || $0.contains("交易类型") })

        guard let tCol = timeIdx, let aCol = amountIdx else {
            throw CSVImportError.unsupportedFormat
        }

        // Build dedupe keys from existing ledger transactions
        var seenFingerprints = Set<String>()
        for tx in snapshot.transactions {
            seenFingerprints.insert(fingerprint(date: tx.date, amount: tx.amount, kind: tx.kind))
        }

        var newRecords: [TransactionRecord] = []
        var duplicateCount = 0
        var skippedNonLedger = 0

        for idx in (startIdx + 1)..<rawLines.count {
            let line = rawLines[idx].trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("---") { continue }

            let cols = parseCSVLine(line).map { cleanCell($0) }
            guard cols.count > max(tCol, aCol) else { continue }

            let timeStr = cols[tCol]
            guard let date = parseDate(timeStr) else { continue }

            // Check status (skip closed / failed / reversed)
            if let sIdx = statusIdx, sIdx < cols.count {
                let st = cols[sIdx]
                if st.contains("已关闭") || st.contains("失败") || st.contains("撤销") || st.contains("已全额退款") {
                    skippedNonLedger += 1
                    continue
                }
            }

            // Direction
            let dirRaw = (directionIdx != nil && directionIdx! < cols.count) ? cols[directionIdx!] : "支出"
            let kind: TransactionKind
            if dirRaw.contains("支出") {
                kind = .expense
            } else if dirRaw.contains("收入") {
                kind = .income
            } else {
                // "不计收支", "中性交易", "/", etc.
                skippedNonLedger += 1
                continue
            }

            // Amount
            let amtCleaned = cols[aCol]
                .replacingOccurrences(of: "¥", with: "")
                .replacingOccurrences(of: "￥", with: "")
                .replacingOccurrences(of: ",", with: "")
                .replacingOccurrences(of: "+", with: "")
                .replacingOccurrences(of: "-", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let amount = Double(amtCleaned), amount > 0 else {
                skippedNonLedger += 1
                continue
            }

            let fp = fingerprint(date: date, amount: amount, kind: kind)
            if seenFingerprints.contains(fp) {
                duplicateCount += 1
                continue
            }
            seenFingerprints.insert(fp)

            let counterparty = (counterpartyIdx != nil && counterpartyIdx! < cols.count) ? sanitizeSlash(cols[counterpartyIdx!]) : ""
            let product = (productIdx != nil && productIdx! < cols.count) ? sanitizeSlash(cols[productIdx!]) : ""
            let billCategory = (catIdx != nil && catIdx! < cols.count) ? sanitizeSlash(cols[catIdx!]) : ""
            let paymentMethod = (paymentIdx != nil && paymentIdx! < cols.count) ? sanitizeSlash(cols[paymentIdx!]) : ""

            let combinedText = "\(billCategory) \(counterparty) \(product)"
            let brandID = ReceiptScannerService.matchBrandID(text: combinedText)
            let categoryID = ReceiptScannerService.inferCategoryID(
                text: combinedText,
                isIncome: kind == .income,
                brandID: brandID
            )
            let matchedAcc = ReceiptScannerService.matchAccount(
                hint: "\(paymentMethod) \(source.accountHint)".lowercased(),
                in: snapshot.accounts
            )

            let rawTitle: String
            if !counterparty.isEmpty {
                rawTitle = counterparty
            } else if !product.isEmpty {
                rawTitle = product
            } else if !billCategory.isEmpty {
                rawTitle = billCategory
            } else {
                rawTitle = kind == .income ? "收入" : "消费"
            }
            let title = String(rawTitle.prefix(24))

            var noteParts: [String] = ["\(source.rawValue)导入"]
            if !product.isEmpty && product != counterparty {
                noteParts.append(String(product.prefix(36)))
            }
            if !paymentMethod.isEmpty {
                noteParts.append(paymentMethod)
            }

            let record = TransactionRecord(
                kind: kind,
                amount: amount,
                currency: .cny,
                date: date,
                categoryID: categoryID,
                accountID: matchedAcc?.id,
                title: title,
                merchantName: counterparty.isEmpty ? nil : counterparty,
                brandID: brandID,
                note: noteParts.joined(separator: " · ")
            )
            newRecords.append(record)
        }

        if newRecords.isEmpty && duplicateCount == 0 {
            throw CSVImportError.noValidRows
        }

        newRecords.sort { $0.date > $1.date }

        return CSVImportPreview(
            source: source,
            fileName: fileURL.lastPathComponent,
            newRecords: newRecords,
            duplicateCount: duplicateCount,
            skippedNonLedgerCount: skippedNonLedger
        )
    }

    // MARK: - Helpers

    private static func decodeChineseCSV(_ data: Data) -> String? {
        // 1. Try UTF-8 first (WeChat Pay exports UTF-8 with BOM)
        if var utf8 = String(data: data, encoding: .utf8) {
            if utf8.hasPrefix("\u{FEFF}") {
                utf8.removeFirst()
            }
            if utf8.contains("交易时间") || utf8.contains("微信") || utf8.contains("支付宝") || utf8.contains("金额") {
                return utf8
            }
        }
        // 2. Try GB18030 (Alipay exports GBK / GB18030)
        let gb18030CF = CFStringEncodings.GB_18030_2000.rawValue
        let gb18030NS = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(gb18030CF))
        let gbEncoding = String.Encoding(rawValue: gb18030NS)
        if let gbStr = String(data: data, encoding: gbEncoding) {
            return gbStr
        }
        return String(data: data, encoding: .utf8)
    }

    private static func parseCSVLine(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false
        let chars = Array(line)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == "\"" {
                if inQuotes && i + 1 < chars.count && chars[i + 1] == "\"" {
                    current.append("\"")
                    i += 1
                } else {
                    inQuotes.toggle()
                }
            } else if c == "," && !inQuotes {
                result.append(current)
                current = ""
            } else {
                current.append(c)
            }
            i += 1
        }
        result.append(current)
        return result
    }

    private static func cleanCell(_ raw: String) -> String {
        raw.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\t\u{FEFF}")))
    }

    private static func sanitizeSlash(_ text: String) -> String {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return (t == "/" || t == "-") ? "" : t
    }

    private static func parseDate(_ str: String) -> Date? {
        let formats = [
            "yyyy-MM-dd HH:mm:ss",
            "yyyy/MM/dd HH:mm:ss",
            "yyyy-MM-dd HH:mm",
            "yyyy/MM/dd HH:mm",
            "yyyy-MM-dd",
            "yyyy/MM/dd"
        ]
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        for f in formats {
            df.dateFormat = f
            if let d = df.date(from: str) { return d }
        }
        return nil
    }

    private static func fingerprint(date: Date, amount: Double, kind: TransactionKind) -> String {
        let minuteBucket = Int(date.timeIntervalSince1970 / 60.0)
        let cents = Int((amount * 100.0).rounded())
        return "\(minuteBucket)_\(cents)_\(kind.rawValue)"
    }
}
