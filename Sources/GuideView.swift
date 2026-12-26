import SwiftUI

struct GuideView: View {
    let done: () -> Void
    @State private var page = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    private let pages: [(icon: String, title: String, text: String)] = [
        ("🥬", "כותבים, והרשימה מסתדרת", "כותבים למטה מה חסר, אפשר עם כמות: ״חלב 2״. כל מוצר נכנס למדף שלו, ואת סדר המדפים קובעים לפי הסופר שלכם."),
        ("🛒", "בסופר: אותיות ענק", "לוחצים ״בסופר״, ונוגעים במוצר כשהוא אצלכם. הוא נופל לסל, והסל מתמלא."),
        ("💬", "קיבלתם רשימה בהודעה?", "מעתיקים, ובתפריט בוחרים ״הדבקת רשימה״. אפשר גם לשלוח את הרשימה כטקסט. הכול נשמר בטלפון, בלי אינטרנט ובלי הרשמה."),
    ]

    var body: some View {
        VStack {
            HStack {
                Spacer()
                Button("דלג", action: done).font(.title3).padding()
            }
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    ScrollView {
                        // טקסט ענק: איור קטן, כדי שהכתוב ייכנס
                        let big = typeSize.isAccessibilitySize
                        VStack(spacing: big ? 12 : 22) {
                            Text(pages[i].icon).font(.system(size: big ? 48 : 96))
                                .frame(width: big ? 86 : 170, height: big ? 86 : 170)
                                .background(Color.tomato.opacity(0.12), in: Circle())
                                .accessibilityHidden(true)
                            Text(pages[i].title).font(.title.bold()).multilineTextAlignment(.center)
                            Text(pages[i].text).font(.title3).multilineTextAlignment(.center)
                        }
                        .padding(.horizontal, big ? 20 : 30)
                        .padding(.top, big ? 8 : 30)
                        // מקום לנקודות הדפים, שלא יכסו את הטקסט
                        .padding(.bottom, 56)
                    }
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            Button {
                if page < pages.count - 1 { withAnimation { page += 1 } } else { done() }
            } label: {
                Text(page < pages.count - 1 ? "הבא" : "מתחילים")
                    .font(.title3.bold()).foregroundStyle(.white).frame(maxWidth: .infinity).padding(8)
            }
            .buttonStyle(.borderedProminent)
            .tint(.tomatoFill)
            .padding(.horizontal, 24)
            Text("בחינם, בלי פרסומות · " + Parser.credit)
                .font(.footnote).foregroundStyle(.secondary).padding(.vertical, 10)
        }
    }
}
