import SwiftUI

private struct Falling: Identifiable {
    let id = UUID()
    let name: String
    let from: CGPoint
}

/// מצב קנייה: אותיות ענק, נגיעה בשורה, והפריט נופל לסל שמתמלא
struct StoreModeView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 32
    @State private var falling: [Falling] = []
    @State private var history: [ShopItem] = []
    @State private var bump = false

    private var total: Int { store.list.items.count }
    private var fill: Double { total == 0 ? 0 : Double(store.basket.count) / Double(total) }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                VStack(spacing: 0) {
                    header
                    ScrollView {
                        LazyVStack(spacing: 10, pinnedViews: .sectionHeaders) {
                            if store.pending.isEmpty { finished }
                            ForEach(store.grouped(store.pending), id: \.0.id) { aisle, items in
                                Section {
                                    ForEach(items) { row($0) }
                                } header: {
                                    Text("\(aisle.icon) \(aisle.title)")
                                        .font(.title3.bold())
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, 6)
                                        .background(Color(.systemBackground))
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 12)
                    }
                    basketBar
                }
                ForEach(falling) { f in
                    FallingChip(name: f.name, from: f.from, to: CGPoint(x: geo.size.width / 2, y: geo.size.height - 45))
                }
            }
            .coordinateSpace(name: "store")
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .sensoryFeedback(.success, trigger: store.basket.count)
    }

    private var header: some View {
        HStack {
            Button("סגירה") { dismiss() }.font(.title3).lineLimit(1).fixedSize()
            Spacer()
            Text(store.pending.isEmpty ? "הכול בסל" : "נשארו \(store.pending.count)")
                .font(.title2.bold())
                .lineLimit(1).minimumScaleFactor(0.6)
            Spacer()
            Button {
                if let last = history.popLast(), store.basket.contains(where: { $0.id == last.id }) {
                    withAnimation { store.toggle(last) }
                }
            } label: { Image(systemName: "arrow.uturn.backward").font(.title2) }
            .accessibilityLabel("ביטול הסימון האחרון")
            .disabled(history.isEmpty)
        }
        .padding()
    }

    private func row(_ item: ShopItem) -> some View {
        HStack(spacing: 14) {
            Circle().strokeBorder(Color.tomato, lineWidth: 3).frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                // מילה לא נשברת באמצע: מקטינים אותה
                Text(item.name).font(.system(size: size, weight: .bold))
                    .lineLimit(item.name.split(separator: " ").count)
                    .minimumScaleFactor(0.5)
                if !item.note.isEmpty { Text(item.note).font(.title3).foregroundStyle(.secondary) }
            }
            Spacer()
            if let q = item.qtyText {
                Text(q).font(.system(size: size * 0.75, weight: .heavy)).foregroundStyle(Color.tomato)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .named("store")) { point in take(item, from: point) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { take(item, from: .zero) }
    }

    private func take(_ item: ShopItem, from point: CGPoint) {
        let chip = Falling(name: item.name, from: point)
        falling.append(chip)
        history.append(item)
        withAnimation(.easeInOut(duration: 0.3)) { store.toggle(item) }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(550))
            falling.removeAll { $0.id == chip.id }
            withAnimation(.spring(duration: 0.25, bounce: 0.6)) { bump = true }
            try? await Task.sleep(for: .milliseconds(200))
            withAnimation { bump = false }
        }
    }

    private var finished: some View {
        VStack(spacing: 16) {
            Text("🎉").font(.system(size: 80)).accessibilityHidden(true)
            Text("סיימתם!").font(.system(size: size * 1.4, weight: .heavy))
            Button {
                store.finishShop()
                dismiss()
            } label: {
                Text("לרוקן את הסל ולסגור").font(.title3.bold()).foregroundStyle(.white).padding(6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.tomatoFill)
        }
        .padding(.top, 60)
    }

    private var basketBar: some View {
        HStack(spacing: 14) {
            ZStack(alignment: .bottom) {
                Color(.tertiarySystemFill)
                Color.leaf.frame(height: 56 * fill)
            }
            .frame(width: 70, height: 56)
            .clipShape(BasketShape())
            .overlay(BasketShape().stroke(Color.primary, lineWidth: 2))
            .scaleEffect(bump ? 1.18 : 1)
            Text("בסל: \(store.basket.count) מתוך \(total)").font(.title3.bold())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.bar)
        .accessibilityElement(children: .combine)
    }
}

private struct FallingChip: View {
    let name: String
    let from: CGPoint
    let to: CGPoint
    @State private var fallen = false

    var body: some View {
        Text(name)
            .font(.title2.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(Color.tomatoFill, in: Capsule())
            .scaleEffect(fallen ? 0.25 : 1)
            .rotationEffect(.degrees(fallen ? 25 : 0))
            .position(fallen || from == .zero ? to : from)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeIn(duration: 0.5)) { fallen = true }
            }
    }
}

struct BasketShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - r.width * 0.16, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.16, y: r.maxY))
        p.closeSubpath()
        return p
    }
}
