import XCTest
@testable import Kniot

@MainActor
final class KniotTests: XCTestCase {
    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        // אפל דוחה העלאה בלי ארבעת הכיוונים
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
    }

    private func parses(_ text: String, _ expected: [ParsedItem], line: UInt = #line) {
        XCTAssertEqual(Parser.parse(text), expected, text, line: line)
    }
    private func item(_ n: String, _ q: Double = 1, _ u: String = "") -> ParsedItem { ParsedItem(name: n, qty: q, unit: u) }

    func testSeparatorsAndNumbers() {
        parses("חלב, לחם\nביצים; גזר", [item("חלב"), item("לחם"), item("ביצים"), item("גזר")])
        parses("חלב 2", [item("חלב", 2)])
        parses("2 חלב", [item("חלב", 2)])
        parses("חלב ×3", [item("חלב", 3)])
        parses("חלב x3", [item("חלב", 3)])
        parses("שלוש חלות", [item("חלות", 3)])
        parses("חלב 3%", [item("חלב 3%")])
        parses("", [])
        parses("   \n,,;\n123\n", [])
    }

    func testUnits() {
        parses("2 ק\"ג תפוחי אדמה", [item("תפוחי אדמה", 2, "ק״ג")])
        parses("חצי קילו חומוס", [item("חומוס", 0.5, "ק״ג")])
        parses("קילו עגבניות", [item("עגבניות", 1, "ק״ג")])
        parses("עגבניות 1,5 קילו", [item("עגבניות", 1.5, "ק״ג")])
        parses("500 גרם של גבינה", [item("גבינה", 500, "גרם")])
        parses("קילו וחצי עגבניות", [item("עגבניות", 1.5, "ק״ג")])
        parses("2 קילו וחצי בשר", [item("בשר", 2.5, "ק״ג")])
        parses("עגבניות קילו וחצי", [item("עגבניות", 1.5, "ק״ג")])
        parses("עגבניות קילו", [item("עגבניות", 1, "ק״ג")])
        parses("2 בקבוקי יין", [item("יין", 2, "בקבוקים")])
        parses("שקיות זבל", [item("שקיות זבל")])
        parses("2 שקיות זבל", [item("שקיות זבל", 2)])
        parses("בקבוק לתינוק", [item("בקבוק לתינוק")])
    }

    func testPastedMessages() {
        parses("[12.5.2026, 10:33] אמא: חלב", [item("חלב")])
        parses("[10:33, 12.5.2026] אבא: חלב", [item("חלב")])
        parses("12/05/2026, 10:33 - אמא: לחם", [item("לחם")])
        parses("צריך לקנות: חלב, לחם", [item("חלב"), item("לחם")])
        parses("לשבת:\n1. *חלב*\n- לחם\n✅ ביצים", [item("חלב"), item("לחם"), item("ביצים")])
    }

    func testAisles() {
        for (name, aisle) in [("חלב", "dairy"), ("עגבניות שרי", "veg"), ("רוטב עגבניות", "cans"), ("שוקולד חלב", "snacks"),
                              ("אפונה קפואה", "frozen"), ("מיץ תפוזים", "drinks"), ("אבקת כביסה", "clean"),
                              ("נייר טואלט", "care"), ("הלחם", "bread"), ("משהו אחר", "other")] {
            XCTAssertEqual(Catalog.classify(name), aisle, name)
        }
    }

    func testStore() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("t-\(UUID()).json")
        let s = Store(file: file)
        s.add("חלב 2, לחם, עגבניות 1 ק״ג, יין 2 בקבוקים")
        s.add("חלב")
        XCTAssertEqual(s.pending.first { $0.name == "חלב" }?.qty, 3)
        let back = Parser.parse(s.shareText)
        XCTAssertEqual(Set(back.map { "\($0.name)|\($0.qty)|\($0.unit)" }),
                       Set(s.pending.map { "\($0.name)|\($0.qty)|\($0.unit)" }))
        s.toggle(s.pending[0])
        s.finishShop()
        XCTAssertEqual(s.pending.count, 3)
        XCTAssertEqual(s.list.lastShop.count, 1)
        s.repeatLastShop()
        s.repeatLastShop()
        XCTAssertEqual(s.pending.count, 4)
        s.newList("לשבת")
        XCTAssertTrue(s.pending.isEmpty)
        s.data.aisleOrder.reverse()
        let again = Store(file: file)
        XCTAssertEqual(again.data.lists.count, 2)
        XCTAssertEqual(again.list.name, "לשבת")
        XCTAssertEqual(again.data.aisleOrder, s.data.aisleOrder)
        s.deleteList(s.data.current)
        s.deleteList(s.data.current)
        XCTAssertEqual(s.data.lists.count, 1)
        XCTAssertEqual(s.list.items.count, 4)
    }

    func testLearnedAisleAndSuggestions() {
        let s = Store(file: nil)
        s.add("משהו")
        var x = s.pending[0]
        x.aisle = "veg"
        s.update(x)
        s.delete(x)
        s.add("משהו")
        XCTAssertEqual(s.pending[0].aisle, "veg")
        XCTAssertEqual(s.suggestions("גב").first?.hasPrefix("גב"), true)
        // פסיק בסוף: מתחילים מוצר חדש, לא משלימים את הקודם
        XCTAssertEqual(s.suggestions("חלב,"), s.suggestions(""))
    }

    func testBrokenFileIsKept() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("b-\(UUID()).json")
        try Data("{broken".utf8).write(to: file)
        let s = Store(file: file)
        XCTAssertEqual(s.data.lists.count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.appendingPathExtension("bak").path))
    }
}
