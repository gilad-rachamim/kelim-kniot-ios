import SwiftUI

enum Screen: String, Identifiable {
    case lists, favorites, aisles, importText
    var id: String { rawValue }
}

struct MainView: View {
    @EnvironmentObject var store: Store
    @AppStorage("seenGuide") private var seenGuide = false
    @State private var text = ""
    @FocusState private var typing: Bool
    @State private var sheet: Screen?
    @State private var editing: ShopItem?
    @State private var shopping = false
    @State private var guide = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            List {
                if store.list.items.isEmpty { emptyState }
                ForEach(store.grouped(store.pending), id: \.0.id) { aisle, items in
                    Section {
                        ForEach(items) { row($0) }
                    } header: { shelf(aisle) }
                }
                if !store.basket.isEmpty {
                    Section {
                        ForEach(store.basket) { row($0) }
                        Button {
                            store.finishShop()
                        } label: {
                            Label("סיימתי את הקנייה", systemImage: "checkmark.circle.fill").fontWeight(.semibold)
                        }
                    } header: {
                        Text("בסל (\(store.basket.count))").font(.headline).foregroundStyle(Color.leaf)
                    }
                }
                Section {} footer: {
                    Text(Parser.credit).frame(maxWidth: .infinity)
                }
            }
            .listStyle(.insetGrouped)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(store.list.name)
            .toolbar { toolbar }
            .safeAreaInset(edge: .bottom) { addBar }
            .sheet(item: $sheet) { s in
                Group {
                    switch s {
                    case .lists: ListsView()
                    case .favorites: FavoritesView()
                    case .aisles: AislesView()
                    case .importText: ImportView()
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
            }
            .sheet(item: $editing) { item in
                EditItemView(item: item).environment(\.layoutDirection, .rightToLeft)
            }
            .fullScreenCover(isPresented: $shopping) {
                StoreModeView().environment(\.layoutDirection, .rightToLeft)
            }
            .fullScreenCover(isPresented: $guide) {
                GuideView { seenGuide = true; guide = false }.environment(\.layoutDirection, .rightToLeft)
            }
            .onAppear(perform: start)
        }
    }

    private func start() {
        #if DEBUG
        if let screen = Demo.screen {
            switch screen {
            case "store": shopping = true
            case "guide": guide = true
            case "typing": text = "ח"; typing = true
            case "edit": editing = store.pending.first
            default: sheet = Screen(rawValue: screen)
            }
            return
        }
        #endif
        if !seenGuide { guide = true }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { guide = true } label: { Image(systemName: "questionmark.circle") }
                .accessibilityLabel("הדרכה")
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            ShareLink(item: store.shareText) { Image(systemName: "square.and.arrow.up") }
                .disabled(store.pending.isEmpty)
                .accessibilityLabel("שיתוף הרשימה")
            Menu {
                Button { sheet = .lists } label: { Label("הרשימות שלי", systemImage: "list.bullet.rectangle") }
                Button { sheet = .favorites } label: { Label("מועדפים", systemImage: "star") }
                Button { sheet = .importText } label: { Label("הדבקת רשימה", systemImage: "doc.on.clipboard") }
                Button { store.repeatLastShop() } label: { Label("כמו בקנייה הקודמת", systemImage: "arrow.counterclockwise") }
                    .disabled(store.list.lastShop.isEmpty)
                Button { sheet = .aisles } label: { Label("סדר המדפים בסופר", systemImage: "arrow.up.arrow.down") }
            } label: { Image(systemName: "ellipsis.circle") }
                .accessibilityLabel("תפריט")
        }
    }

    private var emptyState: some View {
        Section {
            VStack(spacing: 14) {
                Text("🛍️").font(.system(size: 60)).accessibilityHidden(true)
                Text("הרשימה ריקה").font(.title2.bold())
                Text("כותבים למטה מה חסר, או מדביקים רשימה שקיבלתם.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
                if !store.list.lastShop.isEmpty {
                    Button { store.repeatLastShop() } label: {
                        Label("כמו בקנייה הקודמת", systemImage: "arrow.counterclockwise")
                    }.buttonStyle(.bordered)
                }
                Button { sheet = .importText } label: {
                    Label("הדבקת רשימה", systemImage: "doc.on.clipboard")
                }.buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
        }
    }

    private func shelf(_ aisle: Aisle) -> some View {
        HStack(spacing: 8) {
            Text(aisle.icon).accessibilityHidden(true)
            Text(aisle.title).font(.headline).foregroundStyle(.primary).layoutPriority(1)
            Rectangle().fill(Color.tomato.opacity(0.5)).frame(height: 2)
        }
        .textCase(nil)
    }

    private func row(_ item: ShopItem) -> some View {
        HStack(spacing: 12) {
            Button {
                withAnimation { store.toggle(item) }
            } label: {
                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.done ? Color.leaf : Color.tomato)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.done ? "להחזיר לרשימה: \(item.name)" : "לסמן שנקנה: \(item.name)")
            Button { editing = item } label: {
                HStack {
                    VStack(alignment: .leading) {
                        Text(item.name).strikethrough(item.done).foregroundStyle(item.done ? .secondary : .primary)
                        if !item.note.isEmpty { Text(item.note).font(.footnote).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    if let q = item.qtyText {
                        Text(q).font(.subheadline.bold())
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Color.tomato.opacity(0.14), in: Capsule())
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) { store.delete(item) } label: { Label("מחיקה", systemImage: "trash") }
        }
        .swipeActions(edge: .leading) {
            Button { store.toggleFavorite(item.name) } label: {
                Label(store.isFavorite(item.name) ? "הסרה ממועדפים" : "מועדף", systemImage: store.isFavorite(item.name) ? "star.slash" : "star")
            }.tint(.orange)
        }
    }

    private func add(_ s: String) {
        withAnimation { store.add(s) }
    }

    /// בחירת הצעה שומרת את הכמות שכבר הוקלדה
    private func pick(_ name: String) {
        var parts = text.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "," || $0 == "\n" }).map(String.init)
        let last = parts.popLast().flatMap { Parser.parse($0).first }
        for p in parts { store.add(p) }
        withAnimation { store.add(name: name, qty: last?.qty ?? 1, unit: last?.unit ?? "") }
        text = ""
    }

    private var addBar: some View {
        VStack(spacing: 8) {
            let ideas = store.suggestions(text)
            if (typing || !text.isEmpty) && !ideas.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(ideas, id: \.self) { name in
                            Button { pick(name) } label: {
                                Text(name).padding(.horizontal, 14).padding(.vertical, 8)
                                    .background(Color(.secondarySystemBackground), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            HStack(spacing: 10) {
                TextField(typeSize.isAccessibilitySize ? "מה חסר?" : "מה חסר? למשל: חלב 2", text: $text)
                    .focused($typing)
                    .submitLabel(.done)
                    .onSubmit(submit)
                    .padding(12)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                if typing || !text.isEmpty {
                    Button {
                        if text.isEmpty { typing = false } else { add(text); text = "" }
                    } label: {
                        Image(systemName: text.isEmpty ? "keyboard.chevron.compact.down" : "plus.circle.fill").font(.title)
                    }
                    .accessibilityLabel(text.isEmpty ? "סגירת המקלדת" : "הוספה")
                } else if !store.pending.isEmpty || !store.basket.isEmpty {
                    Button { shopping = true } label: {
                        Label("בסופר", systemImage: "cart.fill").font(.headline).foregroundStyle(.white)
                            .lineLimit(1).fixedSize()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.tomatoFill)
                    .controlSize(.large)
                    .accessibilityLabel("מצב קנייה")
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 8)
        .background(.bar)
    }

    /// אנטר מוסיף ומשאיר את המקלדת פתוחה; אנטר על שדה ריק סוגר
    private func submit() {
        if text.isEmpty { return }
        add(text)
        text = ""
        typing = true
    }
}
