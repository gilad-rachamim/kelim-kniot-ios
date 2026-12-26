#if DEBUG
import Foundation

/// נתוני הדגמה לצילומי המסך בענן (לא קיים בגרסת החנות)
enum Demo {
    static var screen: String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-screen"), i + 1 < a.count else { return a.contains("-demo") ? "main" : nil }
        return a[i + 1]
    }

    static let pasted = "רשימה לשבת:\n2 חלות\nיין לקידוש, נרות\n- חצי קילו חומוס\n• ביצים 12\nקוטג׳ 5%"

    @MainActor static func store() -> Store {
        let s = Store(file: nil)
        s.add("עגבניות 1 ק״ג, מלפפונים, בננות, חלב 2, ביצים 12, גבינה צהובה, לחם, 2 חלות, טונה 4, אורז, שוקולד, נייר טואלט, נוזל כלים")
        if let bread = s.pending.first(where: { $0.name == "לחם" }) { s.toggle(bread) }
        if let rice = s.pending.first(where: { $0.name == "אורז" }) { s.toggle(rice) }
        s.data.favorites = ["חלב", "לחם", "ביצים", "עגבניות"]
        return s
    }
}

@MainActor
enum SelfTest {
    static func run() {
        var failed = 0
        func check(_ name: String, _ ok: Bool) {
            print((ok ? "PASS " : "FAIL ") + name)
            if !ok { failed += 1 }
        }
        func parses(_ text: String, _ expected: [ParsedItem]) {
            let got = Parser.parse(text)
            check("parse \(text.debugDescription) -> \(got.map { "\($0.name)|\($0.qty)|\($0.unit)" })", got == expected)
        }
        parses("חלב, לחם\nביצים", [.init(name: "חלב"), .init(name: "לחם"), .init(name: "ביצים")])
        parses("חלב 2", [.init(name: "חלב", qty: 2)])
        parses("2 חלב", [.init(name: "חלב", qty: 2)])
        parses("חלב ×3", [.init(name: "חלב", qty: 3)])
        parses("חלב 3%", [.init(name: "חלב 3%")])
        parses("2 ק\"ג תפוחי אדמה", [.init(name: "תפוחי אדמה", qty: 2, unit: "ק״ג")])
        parses("חצי קילו חומוס", [.init(name: "חומוס", qty: 0.5, unit: "ק״ג")])
        parses("עגבניות 1,5 קילו", [.init(name: "עגבניות", qty: 1.5, unit: "ק״ג")])
        parses("שקיות זבל", [.init(name: "שקיות זבל")])
        parses("2 שקיות זבל", [.init(name: "שקיות זבל", qty: 2)])
        parses("[12.5.2026, 10:33] אמא: חלב", [.init(name: "חלב")])
        parses("12/05/2026, 10:33 - אמא: לחם", [.init(name: "לחם")])
        parses("צריך לקנות: חלב, לחם", [.init(name: "חלב"), .init(name: "לחם")])
        parses("1. *חלב*\n- לחם\n✅ ביצים", [.init(name: "חלב"), .init(name: "לחם"), .init(name: "ביצים")])

        for (name, aisle) in [("חלב", "dairy"), ("עגבניות שרי", "veg"), ("רוטב עגבניות", "cans"), ("שוקולד חלב", "snacks"),
                              ("אפונה קפואה", "frozen"), ("מיץ תפוזים", "drinks"), ("אבקת כביסה", "clean"),
                              ("נייר טואלט", "care"), ("הלחם", "bread"), ("משהו אחר", "other")] {
            check("aisle \(name) -> \(Catalog.classify(name))", Catalog.classify(name) == aisle)
        }

        let file = FileManager.default.temporaryDirectory.appendingPathComponent("selftest-\(UUID()).json")
        let s = Store(file: file)
        s.add("חלב 2, לחם, עגבניות 1 ק״ג, יין 2 בקבוקים")
        s.add("חלב")
        check("merge quantity", s.pending.first { $0.name == "חלב" }?.qty == 3)
        let shared = s.shareText
        let back = Parser.parse(shared)
        check("share round trip \(back.count)", Set(back.map { "\($0.name)|\($0.qty)|\($0.unit)" })
              == Set(s.pending.map { "\($0.name)|\($0.qty)|\($0.unit)" }))
        s.toggle(s.pending[0])
        s.finishShop()
        check("finish shop", s.pending.count == 3 && s.list.lastShop.count == 1 && s.basket.isEmpty)
        s.repeatLastShop()
        s.repeatLastShop()
        check("repeat last shop", s.pending.count == 4)
        s.newList("לשבת")
        check("new list", s.list.name == "לשבת" && s.pending.isEmpty)
        s.data.aisleOrder.reverse()
        let again = Store(file: file)
        check("saved and loaded", again.data.lists.count == 2 && again.list.name == "לשבת" && again.data.aisleOrder == s.data.aisleOrder)
        s.deleteList(s.data.current)
        check("delete list", s.data.lists.count == 1 && s.list.items.count == 4)
        check("suggestions", s.suggestions("גב").first?.hasPrefix("גב") == true)

        print(failed == 0 ? "SELFTEST OK" : "SELFTEST FAILED \(failed)")
        fflush(stdout)
        exit(failed == 0 ? 0 : 1)
    }
}
#endif
