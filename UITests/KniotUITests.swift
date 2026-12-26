import XCTest

final class KniotUITests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() { continueAfterFailure = true }

    private func launch(reset: Bool = true, guide: Bool = false) {
        app.launchEnvironment = reset ? ["UITEST_RESET": "1"] : [:]
        app.launchArguments = ["-AppleLanguages", "(he)", "-AppleLocale", "he_IL"]
        // מדלג על מדריך הפתיחה (@AppStorage("seenGuide"))
        if !guide { app.launchArguments += ["-seenGuide", "YES"] }
        app.launch()
    }

    private func shot(_ name: String) {
        sleep(1)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func audit(_ name: String) {
        shot(name)
        do {
            try app.performAccessibilityAudit { issue in
                print("AUDIT \(name): \(issue.compactDescription) | \(issue.element?.label ?? "-")")
                return true // מדווחים, לא מפילים
            }
        } catch { print("AUDIT \(name): failed to run \(error)") }
    }

    /// SwiftUI עוטף ערכים משולבים בסימני כיווניות
    private func clean(_ s: String) -> String {
        String(String.UnicodeScalarView(s.unicodeScalars.filter { !(0x2066...0x2069).contains($0.value) && !(0x200E...0x200F).contains($0.value) }))
    }

    private func find(_ query: XCUIElementQuery, _ part: String, _ wait: TimeInterval = 10, skipCheckbox: Bool = false) -> XCUIElement? {
        let end = Date().addingTimeInterval(wait)
        repeat {
            for e in query.allElementsBoundByIndex where e.exists && clean(e.label).contains(part) {
                // עיגול הסימון נושא גם הוא את שם המוצר
                if skipCheckbox && (e.label.hasPrefix("לסמן") || e.label.hasPrefix("להחזיר")) { continue }
                return e
            }
            usleep(300_000)
        } while Date() < end
        return nil
    }

    private func has(_ part: String, _ wait: TimeInterval = 10) -> Bool { find(app.staticTexts, part, wait) != nil }

    /// שורה ברשימה (אולי צריך לגלול אליה)
    private func row(_ part: String) -> XCUIElement? {
        for _ in 0..<5 {
            if let e = find(app.cells.buttons, part, 2, skipCheckbox: true) { return e }
            app.swipeUp()
        }
        for _ in 0..<5 {
            app.swipeDown()
            if let e = find(app.cells.buttons, part, 1, skipCheckbox: true) { return e }
        }
        return nil
    }

    private func tap(_ label: String, line: UInt = #line) {
        guard let button = find(app.buttons, label) else { return XCTFail("missing button \(label)", line: line) }
        for _ in 0..<5 where !button.isHittable { app.swipeUp() }
        button.tap()
    }

    /// הקלדה בשדה ההוספה; אנטר מוסיף ומשאיר מקלדת
    private func type(_ items: [String], close: Bool = true) {
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        for i in items { field.typeText(i + "\n") }
        if close { tap("סגירת המקלדת") }
    }

    func testGuideOnceAndEmptyState() {
        launch(guide: true)
        audit("01-guide1")
        tap("הבא"); sleep(1); shot("02-guide2")
        tap("הבא"); sleep(1); shot("03-guide3")
        tap("מתחילים")
        XCTAssertTrue(has("הרשימה ריקה"))
        audit("04-empty")
        app.terminate()
        launch(reset: false, guide: true)
        XCTAssertTrue(has("הרשימה ריקה"))
        XCTAssertFalse(app.buttons["דלג"].exists, "guide shown twice")
    }

    func testTypeHebrewWithQuantities() {
        launch()
        type(["חלב 2", "חצי קילו חומוס", "עגבניות 1.5 קילו", "2 בקבוקי יין", "קילו וחצי בצל", "לחם"], close: false)
        shot("05-typing-after")
        tap("סגירת המקלדת")
        for (name, qty) in [("חלב", "×2"), ("חומוס", "0.5 ק״ג"), ("עגבניות", "1.5 ק״ג"), ("יין", "2 בקבוקים"), ("בצל", "1.5 ק״ג"), ("לחם", "")] {
            guard let r = row(name) else { XCTFail("missing \(name)"); continue }
            XCTAssertTrue(qty.isEmpty || clean(r.label).contains(qty), "\(name): \(clean(r.label))")
        }
        audit("06-list")
    }

    func testAddButtonReachableWithKeyboard() {
        launch()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("גב")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "no keyboard")
        audit("07-keyboard-suggestions")
        let add = app.buttons["הוספה"].firstMatch
        XCTAssertTrue(add.isHittable, "add button hidden")
        XCTAssertTrue(field.isHittable, "field hidden")
        XCTAssertLessThanOrEqual(add.frame.maxY, app.keyboards.firstMatch.frame.minY + 1, "add button under keyboard")
        // הצעה נוגעים ונוספת
        XCTAssertNotNil(find(app.scrollViews.buttons, "גבינה"))
        find(app.scrollViews.buttons, "גבינה")?.tap()
        XCTAssertNotNil(row("גבינה"))
        field.tap()
        field.typeText("ביצים 12")
        add.tap()
        XCTAssertNotNil(row("ביצים"))
    }

    func testCheckOffFinishAndRepeat() {
        launch()
        type(["חלב", "לחם"])
        tap("לסמן שנקנה: חלב")
        XCTAssertTrue(has("בסל (1)"))
        shot("08-basket")
        tap("להחזיר לרשימה: חלב")
        XCTAssertFalse(has("בסל (", 2))
        tap("לסמן שנקנה: חלב")
        tap("סיימתי את הקנייה")
        XCTAssertNil(find(app.cells.buttons, "חלב", 2))
        XCTAssertNotNil(row("לחם"))
        tap("תפריט")
        tap("כמו בקנייה הקודמת")
        XCTAssertNotNil(row("חלב"))
    }

    func testSwipeToDeleteAndFavorite() {
        launch()
        type(["חלב", "לחם"])
        // בעברית: מחיקה נחשפת בהחלקה ימינה, מועדף בהחלקה שמאלה
        row("לחם")?.swipeLeft()
        shot("09-swipe-favorite")
        if let fav = find(app.buttons, "מועדף", 3), fav.isHittable { fav.tap() }
        sleep(1)
        row("חלב")?.swipeRight()
        shot("10-swipe-delete")
        if let del = find(app.buttons, "מחיקה", 3), del.isHittable { del.tap() }
        sleep(1)
        XCTAssertNil(find(app.cells.buttons, "חלב", 2), "not deleted")
        XCTAssertNotNil(row("לחם"))
        tap("תפריט")
        tap("מועדפים")
        XCTAssertNotNil(find(app.buttons, "לחם"), "favorite not saved")
        audit("11-favorites")
    }

    func testStoreMode() {
        launch()
        type(["חלב 2", "עגבניות 1 קילו", "נייר טואלט"])
        tap("מצב קנייה")
        XCTAssertTrue(has("נשארו 3"))
        audit("12-store")
        tap("חלב")
        XCTAssertTrue(has("נשארו 2"))
        tap("ביטול הסימון האחרון")
        XCTAssertTrue(has("נשארו 3"))
        for n in ["עגבניות", "חלב", "נייר טואלט"] { tap(n); sleep(1) }
        XCTAssertTrue(has("סיימתם"))
        audit("13-store-done")
        tap("לרוקן את הסל ולסגור")
        XCTAssertTrue(has("הרשימה ריקה"))
    }

    func testListSurvivesRelaunch() {
        launch()
        type(["חלב 3", "לחם"])
        tap("לסמן שנקנה: לחם")
        sleep(1)
        app.terminate()
        launch(reset: false)
        XCTAssertTrue(has("בסל (1)"))
        guard let r = row("חלב") else { return XCTFail("lost after relaunch") }
        XCTAssertTrue(clean(r.label).contains("×3"), clean(r.label))
        shot("14-relaunch")
    }

    func testPasteImportEditListsAisles() {
        launch()
        tap("הדבקת רשימה")
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        editor.tap()
        editor.typeText("לשבת:\n2 חלות\nיין לקידוש, נרות")
        XCTAssertTrue(has("נמצאו 3"))
        audit("15-import")
        tap("הוספה")
        guard let r = row("חלות") else { return XCTFail("import failed") }
        r.tap()
        XCTAssertTrue(app.buttons["שמירה"].waitForExistence(timeout: 10))
        audit("16-edit")
        tap("שמירה")
        tap("תפריט")
        shot("17-menu")
        tap("הרשימות שלי")
        audit("18-lists")
        let name = app.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS %@", "לשבת")).firstMatch
        name.tap()
        name.typeText("לחג\n")
        XCTAssertTrue(app.navigationBars["לחג"].waitForExistence(timeout: 10), "new list not opened")
        tap("תפריט")
        tap("סדר המדפים בסופר")
        audit("19-aisles")
        tap("סגור")
    }
}
