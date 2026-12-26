import SwiftUI

extension Color {
    static let tomato = Color("AccentColor")
    /// רקע כפתורים: כהה מספיק לטקסט לבן גם במצב כהה
    static let tomatoFill = Color(red: 0.80, green: 0.20, blue: 0.14)
    static let leaf = Color(red: 0.18, green: 0.54, blue: 0.27)
}

@main
struct KniotApp: App {
    @StateObject private var store: Store

    init() {
        #if DEBUG
        // בדיקות בענן: התחלה נקייה
        if ProcessInfo.processInfo.environment["UITEST_RESET"] == "1" {
            try? FileManager.default.removeItem(at: Store.defaultFile)
            UserDefaults.standard.removeObject(forKey: "seenGuide")
        }
        if ProcessInfo.processInfo.arguments.contains("-selftest") { SelfTest.run() }
        if ProcessInfo.processInfo.arguments.contains("-demo") {
            _store = StateObject(wrappedValue: Demo.store())
            return
        }
        #endif
        _store = StateObject(wrappedValue: Store(file: Store.defaultFile))
    }

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "he_IL"))
                .tint(.tomato)
        }
    }
}
