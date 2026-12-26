import SwiftUI

private struct CloseButton: ToolbarContent {
    let dismiss: DismissAction
    var title = "סגור"
    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button(title) { dismiss() } }
    }
}

struct EditItemView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var item: ShopItem

    var body: some View {
        NavigationStack {
            Form {
                Section("מוצר") {
                    TextField("שם", text: $item.name)
                    TextField("הערה (מותג, גודל...)", text: $item.note)
                }
                Section("כמות") {
                    Stepper(value: $item.qty, in: Qty.step(item.unit)...9999, step: Qty.step(item.unit)) {
                        Text(verbatim: Qty.number(item.qty)).font(.title2.bold())
                    }
                    Picker("יחידה", selection: $item.unit) {
                        ForEach(Qty.units, id: \.self) { u in Text(u.isEmpty ? "יחידות" : u).tag(u) }
                    }
                    .onChange(of: item.unit) { old, new in
                        if new == "גרם" && item.qty < 50 { item.qty = 100 }
                        if old == "גרם" && new != "גרם" && item.qty >= 50 { item.qty = 1 }
                    }
                }
                Section {
                    Picker("מדף בסופר", selection: $item.aisle) {
                        ForEach(Aisle.all) { a in Text("\(a.icon) \(a.title)").tag(a.id) }
                    }
                    Button {
                        store.toggleFavorite(item.name)
                    } label: {
                        Label(store.isFavorite(item.name) ? "במועדפים" : "הוספה למועדפים",
                              systemImage: store.isFavorite(item.name) ? "star.fill" : "star")
                    }
                    Button(role: .destructive) {
                        store.delete(item)
                        dismiss()
                    } label: { Label("מחיקה מהרשימה", systemImage: "trash") }
                }
            }
            .navigationTitle("עריכה")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseButton(dismiss: dismiss, title: "ביטול")
                ToolbarItem(placement: .confirmationAction) {
                    Button("שמירה") {
                        store.update(item)
                        dismiss()
                    }
                    .disabled(item.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

struct ListsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""
    @State private var renaming: ShopList?
    @State private var renameText = ""
    @State private var deleting: ShopList?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.data.lists) { l in
                        Button {
                            store.data.current = l.id
                            dismiss()
                        } label: {
                            HStack {
                                Text(l.name).foregroundStyle(.primary)
                                Spacer()
                                Text("\(l.items.filter { !$0.done }.count)").foregroundStyle(.secondary)
                                Image(systemName: "checkmark").opacity(l.id == store.data.current ? 1 : 0)
                            }
                        }
                        .swipeActions {
                            if store.data.lists.count > 1 {
                                Button("מחיקה") { deleting = l }.tint(.red)
                            }
                            Button("שינוי שם") { renaming = l; renameText = l.name }.tint(.orange)
                        }
                    }
                } footer: { Text("החלקה על רשימה: שינוי שם או מחיקה.") }
                Section("רשימה חדשה") {
                    HStack {
                        TextField("למשל: לשבת", text: $newName).onSubmit(create)
                        Button("יצירה", action: create)
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .navigationTitle("הרשימות שלי")
            .toolbar { CloseButton(dismiss: dismiss) }
            .alert("שם הרשימה", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("שם", text: $renameText)
                Button("שמירה") {
                    let n = renameText.trimmingCharacters(in: .whitespaces)
                    if let r = renaming, !n.isEmpty { store.rename(r.id, to: n) }
                }
                Button("ביטול", role: .cancel) {}
            }
            .confirmationDialog("למחוק את הרשימה \"\(deleting?.name ?? "")\"?",
                                isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                                titleVisibility: .visible) {
                Button("מחיקה", role: .destructive) { if let d = deleting { store.deleteList(d.id) } }
                Button("ביטול", role: .cancel) {}
            }
        }
    }

    private func create() {
        let n = newName.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        store.newList(n)
        dismiss()
    }
}

struct FavoritesView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""

    private func onList(_ name: String) -> Bool {
        store.pending.contains { Catalog.normalize($0.name) == Catalog.normalize(name) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("מוצר שקונים תמיד", text: $newName).onSubmit(addFavorite)
                        Button("שמירה", action: addFavorite)
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                Section {
                    ForEach(store.data.favorites, id: \.self) { name in
                        Button {
                            if !onList(name) { store.add(name: name) }
                        } label: {
                            HStack {
                                Text(name).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: onList(name) ? "checkmark.circle.fill" : "plus.circle")
                                    .font(.title2)
                                    .foregroundStyle(onList(name) ? Color.leaf : Color.tomato)
                            }
                        }
                    }
                    .onDelete { store.data.favorites.remove(atOffsets: $0) }
                } footer: {
                    Text(store.data.favorites.isEmpty
                         ? "אין עדיין מועדפים. אפשר לכתוב כאן, או להחליק על מוצר ברשימה."
                         : "נגיעה מוסיפה לרשימה. החלקה מסירה מהמועדפים.")
                }
                if !store.data.favorites.isEmpty {
                    Button("להוסיף את כולם לרשימה") {
                        for n in store.data.favorites where !onList(n) { store.add(name: n) }
                        dismiss()
                    }
                }
            }
            .navigationTitle("מועדפים")
            .toolbar { CloseButton(dismiss: dismiss) }
        }
    }

    private func addFavorite() {
        let n = newName.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        if !store.isFavorite(n) { store.toggleFavorite(n) }
        newName = ""
    }
}

struct AislesView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.data.aisleOrder, id: \.self) { id in
                        Text("\(Aisle.by(id).icon) \(Aisle.by(id).title)")
                    }
                    .onMove { store.data.aisleOrder.move(fromOffsets: $0, toOffset: $1) }
                } header: {
                    Text("גוררים לפי הסדר שבו הולכים בסופר שלכם").textCase(nil)
                }
                Button("חזרה לסדר המקורי") { store.data.aisleOrder = Aisle.all.map(\.id) }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("סדר המדפים")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { CloseButton(dismiss: dismiss) }
        }
    }
}

struct ImportView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        let found = Parser.parse(text)
        NavigationStack {
            List {
                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 140)
                        .accessibilityLabel("הטקסט להדבקה")
                    PasteButton(payloadType: String.self) { strings in
                        let pasted = strings.joined(separator: "\n")
                        Task { @MainActor in text = pasted }
                    }
                } header: {
                    Text("מדביקים הודעה: מוצר בכל שורה, או מופרדים בפסיקים").textCase(nil)
                }
                if !found.isEmpty {
                    Section("נמצאו \(found.count) מוצרים") {
                        ForEach(found.indices, id: \.self) { i in
                            HStack {
                                Text(Aisle.by(store.aisle(for: found[i].name)).icon)
                                Text(found[i].name)
                                Spacer()
                                Text(Qty.label(found[i].qty, found[i].unit) ?? "").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("הדבקת רשימה")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseButton(dismiss: dismiss, title: "ביטול")
                ToolbarItem(placement: .confirmationAction) {
                    Button("הוספה") {
                        for p in found { store.add(name: p.name, qty: p.qty, unit: p.unit) }
                        dismiss()
                    }
                    .disabled(found.isEmpty)
                }
            }
            .onAppear {
                #if DEBUG
                if Demo.screen == "importText" { text = Demo.pasted }
                #endif
            }
        }
    }
}
