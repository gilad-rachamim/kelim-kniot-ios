import SwiftUI

struct ShopItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var qty: Double = 1
    var unit: String = ""
    var aisle: String = Aisle.other
    var note: String = ""
    var done = false

    var qtyText: String? { Qty.label(qty, unit) }
}

enum Qty {
    static let units = ["", "ק״ג", "גרם", "ליטר", "חבילות", "שקיות", "בקבוקים", "קרטונים", "קופסאות"]
    static let singular = ["חבילות": "חבילה", "שקיות": "שקית", "בקבוקים": "בקבוק", "קרטונים": "קרטון", "קופסאות": "קופסה"]

    static func number(_ q: Double) -> String {
        q == q.rounded() ? String(Int(q)) : String(format: "%g", q)
    }

    /// nil = יחידה אחת, אין מה להציג
    static func label(_ q: Double, _ unit: String) -> String? {
        if unit.isEmpty { return q == 1 ? nil : "×" + number(q) }
        if q == 1, let one = singular[unit] { return "1 " + one }
        return number(q) + " " + unit
    }

    static func step(_ unit: String) -> Double {
        switch unit {
        case "גרם": return 100
        case "ק״ג", "ליטר": return 0.5
        default: return 1
        }
    }
}

struct ShopList: Identifiable, Codable {
    var id = UUID()
    var name: String
    var items: [ShopItem] = []
    var lastShop: [ShopItem] = []
}

struct AppData: Codable {
    var lists: [ShopList] = [ShopList(name: "הקניות שלי")]
    var current = UUID()
    var favorites: [String] = []
    var aisleOrder: [String] = Aisle.all.map(\.id)
    var counts: [String: Int] = [:]
    var learned: [String: String] = [:]
}

@MainActor
final class Store: ObservableObject {
    @Published var data: AppData { didSet { save() } }
    private let file: URL?

    init(file: URL?) {
        self.file = file
        var loaded = AppData()
        if let file, let raw = try? Data(contentsOf: file) {
            if let d = try? JSONDecoder().decode(AppData.self, from: raw) {
                loaded = d
            } else {
                // לא דורסים קובץ שלא נקרא - שומרים עותק בצד
                try? raw.write(to: file.appendingPathExtension("bak"))
            }
        }
        if loaded.lists.isEmpty { loaded.lists = [ShopList(name: "הקניות שלי")] }
        if !loaded.lists.contains(where: { $0.id == loaded.current }) { loaded.current = loaded.lists[0].id }
        for a in Aisle.all where !loaded.aisleOrder.contains(a.id) { loaded.aisleOrder.append(a.id) }
        data = loaded
    }

    static var defaultFile: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("kniot.json")
    }

    private func save() {
        guard let file, let raw = try? JSONEncoder().encode(data) else { return }
        try? raw.write(to: file, options: .atomic)
    }

    // MARK: רשימה נוכחית
    var list: ShopList {
        get { data.lists.first { $0.id == data.current } ?? data.lists[0] }
        set {
            if let i = data.lists.firstIndex(where: { $0.id == newValue.id }) { data.lists[i] = newValue }
        }
    }
    var pending: [ShopItem] { list.items.filter { !$0.done } }
    var basket: [ShopItem] { list.items.filter(\.done) }

    /// פריטים לפי סדר המדפים של המשתמש
    func grouped(_ items: [ShopItem]) -> [(Aisle, [ShopItem])] {
        data.aisleOrder.compactMap { id in
            let inside = items.filter { $0.aisle == id }
            return inside.isEmpty ? nil : (Aisle.by(id), inside)
        }
    }

    func aisle(for name: String) -> String {
        data.learned[Catalog.normalize(name)] ?? Catalog.classify(name)
    }

    func add(_ text: String) {
        for p in Parser.parse(text) { add(name: p.name, qty: p.qty, unit: p.unit) }
    }

    func add(name: String, qty: Double = 1, unit: String = "", note: String = "") {
        var l = list
        let key = Catalog.normalize(name)
        if let i = l.items.firstIndex(where: { Catalog.normalize($0.name) == key }) {
            if l.items[i].done {
                l.items[i].done = false
                l.items[i].qty = qty
                l.items[i].unit = unit
            } else if l.items[i].unit == unit {
                l.items[i].qty += qty
            } else {
                l.items[i].qty = qty
                l.items[i].unit = unit
            }
        } else {
            l.items.append(ShopItem(name: name, qty: qty, unit: unit, aisle: aisle(for: name), note: note))
        }
        list = l
        data.counts[name, default: 0] += 1
    }

    func toggle(_ item: ShopItem) {
        var l = list
        guard let i = l.items.firstIndex(where: { $0.id == item.id }) else { return }
        l.items[i].done.toggle()
        list = l
    }

    func update(_ item: ShopItem) {
        var l = list
        guard let i = l.items.firstIndex(where: { $0.id == item.id }) else { return }
        if l.items[i].aisle != item.aisle { data.learned[Catalog.normalize(item.name)] = item.aisle }
        l.items[i] = item
        list = l
    }

    func delete(_ item: ShopItem) {
        var l = list
        l.items.removeAll { $0.id == item.id }
        list = l
    }

    func finishShop() {
        var l = list
        let bought = l.items.filter(\.done)
        guard !bought.isEmpty else { return }
        l.lastShop = bought.map { var x = $0; x.done = false; return x }
        l.items.removeAll(where: \.done)
        list = l
    }

    func repeatLastShop() {
        var l = list
        for old in l.lastShop where !l.items.contains(where: { Catalog.normalize($0.name) == Catalog.normalize(old.name) && !$0.done }) {
            l.items.removeAll { Catalog.normalize($0.name) == Catalog.normalize(old.name) }
            var x = old
            x.id = UUID()
            l.items.append(x)
        }
        list = l
    }

    // MARK: מועדפים והצעות
    func isFavorite(_ name: String) -> Bool { data.favorites.contains(name) }

    func toggleFavorite(_ name: String) {
        if let i = data.favorites.firstIndex(of: name) { data.favorites.remove(at: i) }
        else { data.favorites.append(name) }
    }

    func suggestions(_ text: String) -> [String] {
        let onList = Set(pending.map { Catalog.normalize($0.name) })
        let typed = text.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "," || $0 == "\n" }).last.map(String.init) ?? ""
        let query = Catalog.normalize(Parser.parse(typed).first?.name ?? "")
        let history = data.counts.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.map(\.key)
        let pool: [String] = query.isEmpty ? data.favorites + history : data.favorites + history + Catalog.names
        var seen = onList
        var first: [String] = [], later: [String] = []
        for name in pool {
            let n = Catalog.normalize(name)
            if seen.contains(n) { continue }
            if query.isEmpty || n.hasPrefix(query) { first.append(name) }
            else if n.contains(" " + query) { later.append(name) }
            else { continue }
            seen.insert(n)
        }
        return Array((first + later).prefix(8))
    }

    // MARK: רשימות
    func newList(_ name: String) {
        let l = ShopList(name: name)
        data.lists.append(l)
        data.current = l.id
    }

    func rename(_ id: UUID, to name: String) {
        if let i = data.lists.firstIndex(where: { $0.id == id }) { data.lists[i].name = name }
    }

    func deleteList(_ id: UUID) {
        guard data.lists.count > 1 else { return }
        var d = data
        d.lists.removeAll { $0.id == id }
        if d.current == id { d.current = d.lists[0].id }
        data = d
    }

    var shareText: String { Parser.export(name: list.name, groups: grouped(pending)) }
}
