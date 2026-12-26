import Foundation

struct ParsedItem: Equatable {
    var name: String
    var qty: Double = 1
    var unit: String = ""
}

/// טקסט חופשי (הודעת ווטסאפ, שורות או פסיקים) לפריטים, ובחזרה
enum Parser {
    static let credit = "מיזם הכלים של גילעד רחמים"

    private static let unitAlias: [String: String] = [
        "ק״ג": "ק״ג", "קג": "ק״ג", "קילו": "ק״ג", "גרם": "גרם", "גר׳": "גרם", "ליטר": "ליטר", "ליטרים": "ליטר",
        "חבילה": "חבילות", "חבילות": "חבילות", "חב׳": "חבילות", "שקית": "שקיות", "שקיות": "שקיות",
        "בקבוק": "בקבוקים", "בקבוקים": "בקבוקים", "קרטון": "קרטונים", "קרטונים": "קרטונים",
        "קופסה": "קופסאות", "קופסא": "קופסאות", "קופסאות": "קופסאות",
        "בקבוקי": "בקבוקים", "חבילת": "חבילות", "קופסת": "קופסאות", "יח׳": "", "יחידות": "",
    ]
    private static let numberWords: [String: Double] = [
        "שני": 2, "שתי": 2, "שניים": 2, "שתיים": 2, "שלוש": 3, "שלושה": 3, "ארבע": 4, "ארבעה": 4,
        "חמש": 5, "חמישה": 5, "שש": 6, "שישה": 6,
    ]

    static func parse(_ text: String) -> [ParsedItem] {
        var out: [ParsedItem] = []
        for raw in text.components(separatedBy: .newlines) {
            var line = clean(raw)
            if line.isEmpty || line.hasPrefix("🛒") || line.contains(credit) { continue }
            if line.hasSuffix(":") { continue }
            // "צריך לקנות: חלב, לחם"
            if let colon = line.firstIndex(of: ":") {
                let head = line[..<colon]
                if head.split(separator: " ").count <= 3, !head.contains(where: \.isNumber) {
                    line = String(line[line.index(after: colon)...])
                }
            }
            // פסיק בין שתי ספרות הוא שבר עשרוני
            line = line.replacingOccurrences(of: "(?<=\\d),(?=\\d)", with: ".", options: .regularExpression)
            for part in line.split(whereSeparator: { $0 == "," || $0 == ";" }) {
                if let item = one(clean(String(part))) { out.append(item) }
            }
        }
        return out
    }

    private static func clean(_ raw: String) -> String {
        var s = raw.replacingOccurrences(of: "[\\u200E\\u200F\\u202A-\\u202E\\u2066-\\u2069]", with: "", options: .regularExpression)
        let patterns = [
            "^\\s*\\[\\d{1,2}[./]\\d{1,2}[./]\\d{2,4},? [\\d:]+\\] [^:]{1,40}: ",      // [12.5.2026, 10:33] שם:
            "^\\s*\\[[\\d:]+,? \\d{1,2}[./]\\d{1,2}[./]\\d{2,4}\\] [^:]{1,40}: ",      // [10:33, 12.5.2026] שם:
            "^\\s*\\d{1,2}[./]\\d{1,2}[./]\\d{2,4},? [\\d:]+ - [^:]{1,40}: ",          // ייצוא צ׳אט
            "^\\s*(?:[-–—•·*▫▪◽◾☐□✅✔☑🔸🔹]\\uFE0F?\\s*)+",
            "^\\s*\\d{1,2}[.)]\\s+",
        ]
        for p in patterns { s = s.replacingOccurrences(of: p, with: "", options: .regularExpression) }
        s = s.replacingOccurrences(of: "*", with: "")
        return s.trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".")))
    }

    private static func value(_ s: String) -> Double? {
        var t = s
        if t.hasPrefix("×") || t.hasPrefix("x") || t.hasPrefix("X") { t.removeFirst() }
        else if t.hasSuffix("×") { t.removeLast() }
        guard t.range(of: "^([1-9]\\d{0,3}(\\.\\d+)?|0\\.\\d+)$", options: .regularExpression) != nil else { return nil }
        return Double(t)
    }

    private static func one(_ text: String) -> ParsedItem? {
        var w = text.split(whereSeparator: \.isWhitespace).map(String.init).filter { !["-", "–", "—"].contains($0) }
        guard !w.isEmpty else { return nil }
        var qty = 1.0, unit = ""
        func unitOf(_ s: String) -> String? { unitAlias[Catalog.normalize(s)] }
        // "שקיות זבל" הוא מוצר ולא יחידת מידה
        func isProduct(_ parts: ArraySlice<String>) -> Bool { Catalog.index[Catalog.normalize(parts.joined(separator: " "))] != nil }
        // "קילו וחצי עגבניות"
        var half = 0.0
        if let i = w.indices.dropFirst().first(where: { w[$0] == "וחצי" && unitOf(w[$0 - 1]) != nil }) {
            w.remove(at: i)
            half = 0.5
        }

        if w.count > 1, let v = value(w[0]) ?? numberWords[w[0]] {
            qty = v
            w.removeFirst()
            if w.count > 1, let u = unitOf(w[0]), !isProduct(w[...]) { unit = u; w.removeFirst() }
        } else if w.count > 2, w[0] == "חצי", let u = unitOf(w[1]) {
            qty = 0.5
            unit = u
            w.removeFirst(2)
        } else if w.count > 1, unitOf(w[0]) == "ק״ג" {
            unit = "ק״ג"
            w.removeFirst()
        } else if w.count > 2, let v = value(w[w.count - 2]), let u = unitOf(w[w.count - 1]) {
            qty = v
            unit = u
            w.removeLast(2)
        } else if w.count > 1, let v = value(w[w.count - 1]), w[w.count - 2] != "ב" {
            qty = v
            w.removeLast()
        } else if w.count > 1, unitOf(w[w.count - 1]) == "ק״ג" {
            unit = "ק״ג"
            w.removeLast()
        }
        if !unit.isEmpty { qty += half }
        if w.count > 1, w[0] == "של" { w.removeFirst() }
        let name = w.joined(separator: " ")
        guard name.contains(where: { $0.isLetter }) else { return nil }
        return ParsedItem(name: name, qty: qty, unit: unit)
    }

    static func export(name: String, groups: [(Aisle, [ShopItem])]) -> String {
        var lines = ["🛒 " + name]
        for (aisle, items) in groups {
            lines.append("")
            lines.append("*\(aisle.title):*")
            for i in items {
                let q = i.qtyText.map { " " + $0 } ?? ""
                lines.append("▫️ " + i.name + q)
            }
        }
        lines.append("")
        lines.append("רשימת קניות · " + credit)
        return lines.joined(separator: "\n")
    }
}
