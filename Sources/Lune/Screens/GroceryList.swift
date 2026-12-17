import SwiftUI

// MARK: - Grocery list
// Opened from the cart on Today. Staples for the days ahead, not full recipes: the phase
// guide's foods for each day she's shopping for, following the cycle into the next phase.
// No amounts. Each item carries two tags, its phase and what it helps. Ticking an item
// moves it into "In your kitchen", so Today's recipes and the generator use what she bought.

/// Where a staple sits in the shop and which meals it suits.
struct GroceryInfo {
    let aisle: GroceryAisle
    let meals: Set<MealType>
}

enum GroceryAisle: String, CaseIterable {
    case produce = "Produce"
    case protein = "Protein"
    case fridge = "Dairy & eggs"
    case pantry = "Pantry"
}

private let B: MealType = .breakfast, L: MealType = .lunch, D: MealType = .dinner

/// Every food the phase guide suggests. Anything missing defaults to the pantry, all meals.
let groceryInfo: [String: GroceryInfo] = [
    "Almonds": .init(aisle: .pantry, meals: [B, L]),
    "Avocado": .init(aisle: .produce, meals: [B, L]),
    "Banana": .init(aisle: .produce, meals: [B]),
    "Beetroot": .init(aisle: .produce, meals: [L, D]),
    "Berries": .init(aisle: .produce, meals: [B]),
    "Bone broth": .init(aisle: .pantry, meals: [L, D]),
    "Broccoli": .init(aisle: .produce, meals: [L, D]),
    "Brown rice": .init(aisle: .pantry, meals: [L, D]),
    "Celery": .init(aisle: .produce, meals: [L]),
    "Chia seeds": .init(aisle: .pantry, meals: [B]),
    "Chicken": .init(aisle: .protein, meals: [L, D]),
    "Chickpeas": .init(aisle: .pantry, meals: [L, D]),
    "Citrus": .init(aisle: .produce, meals: [B]),
    "Corn": .init(aisle: .produce, meals: [L, D]),
    "Cucumber": .init(aisle: .produce, meals: [L]),
    "Dark chocolate": .init(aisle: .pantry, meals: [B, L, D]),
    "Dates": .init(aisle: .pantry, meals: [B]),
    "Edamame": .init(aisle: .protein, meals: [L, D]),
    "Eggs": .init(aisle: .fridge, meals: [B, L]),
    "Fennel": .init(aisle: .produce, meals: [L, D]),
    "Figs": .init(aisle: .produce, meals: [B]),
    "Flax seeds": .init(aisle: .pantry, meals: [B]),
    "Ginger": .init(aisle: .produce, meals: [L, D]),
    "Greek yogurt": .init(aisle: .fridge, meals: [B]),
    "Kefir": .init(aisle: .fridge, meals: [B]),
    "Kimchi": .init(aisle: .fridge, meals: [L, D]),
    "Kiwi": .init(aisle: .produce, meals: [B]),
    "Leafy greens": .init(aisle: .produce, meals: [L, D]),
    "Lentils": .init(aisle: .pantry, meals: [L, D]),
    "Oats": .init(aisle: .pantry, meals: [B]),
    "Peppermint tea": .init(aisle: .pantry, meals: [B, L, D]),
    "Pumpkin seeds": .init(aisle: .pantry, meals: [B, L]),
    "Quinoa": .init(aisle: .pantry, meals: [L, D]),
    "Arugula": .init(aisle: .produce, meals: [L]),
    "Salmon": .init(aisle: .protein, meals: [L, D]),
    "Sourdough": .init(aisle: .pantry, meals: [B, L]),
    "Spinach": .init(aisle: .produce, meals: [L, D]),
    "Sunflower seeds": .init(aisle: .pantry, meals: [B, L]),
    "Sweet potato": .init(aisle: .produce, meals: [L, D]),
    "Tofu": .init(aisle: .protein, meals: [L, D]),
    "Turkey": .init(aisle: .protein, meals: [L, D]),
    "Turmeric": .init(aisle: .pantry, meals: [L, D]),
    "Walnuts": .init(aisle: .pantry, meals: [B, L]),
    "Yogurt": .init(aisle: .fridge, meals: [B]),
]

/// The short "what it helps" tag for a benefit row.
private func helpsTag(_ rowTitle: String) -> String {
    switch rowTitle {
    case "Cramps & mood", "Cramps & sleep": return "Cramps"
    case "Energy & gut", "Low energy":      return "Energy"
    case "Fiber & antioxidants":            return "Gut"
    case "Iron & warmth":                   return "Iron"
    case "Low mood":                        return "Mood"
    default:                                return rowTitle.components(separatedBy: " ").first ?? rowTitle
    }
}

struct GroceryItem: Identifiable {
    let food: GuideFood
    let phase: String
    let helps: String
    let aisle: GroceryAisle
    let fromWeekday: String?     // set when the item is for a phase that starts later
    var id: String { food.name }
}

extension AppState {
    /// The staples for `days` days from today, for the chosen meals. Each phase covered gives
    /// a few foods, more the more days of it the list covers; a food appears once, under the
    /// first phase that suggests it. `start` is how many days from today the shop begins.
    func groceryItems(start: Int = 0, days: Int, meals: Set<MealType>) -> [GroceryItem] {
        let cal = Calendar.current
        let weekday = DateFormatter()
        weekday.dateFormat = "EEE"

        // Group the days into runs of the same phase.
        var runs: [(phase: String, from: Int, count: Int)] = []
        for i in start..<(start + max(days, 1)) {
            let day = (cycleDay - 1 + i) % max(cycleLength, 1) + 1
            let name = cyclePhase(day: day, length: cycleLength).name
            if let last = runs.last, last.phase == name {
                runs[runs.count - 1].count += 1
            } else {
                runs.append((name, i, 1))
            }
        }

        let order: [FocusKind] = [.lead, .cravings, .debloat, .comfort, .energy]
        var seen = Set<String>()
        var out: [GroceryItem] = []
        for (index, run) in runs.enumerated() {
            guard let guide = phaseGuides[run.phase] else { continue }
            let cap = 3 + 2 * run.count
            let from: String? = index == 0 ? nil
                : weekday.string(from: cal.date(byAdding: .day, value: run.from, to: Date()) ?? Date())
            var added = 0
            for kind in order {
                guard let focus = guide.focuses[kind] else { continue }
                for food in focus.foods(for: profile.diet, limit: 8) where added < cap && !seen.contains(food.name) {
                    let info = groceryInfo[food.name] ?? GroceryInfo(aisle: .pantry, meals: [B, L, D])
                    guard !info.meals.isDisjoint(with: meals) else { continue }
                    seen.insert(food.name)
                    added += 1
                    out.append(GroceryItem(food: food, phase: run.phase, helps: helpsTag(focus.rowTitle),
                                           aisle: info.aisle, fromWeekday: from))
                }
            }
        }
        return out
    }
}

struct GroceryListSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    // Kept between visits; ticks clear on a new day. The range is in days from today, 0–6.
    @AppStorage("groceryStart") private var startRaw = 0
    @AppStorage("groceryEnd") private var endRaw = 4
    @State private var dragging: Handle?

    private enum Handle { case start, end }
    private let window = 7
    private var start: Int { min(max(startRaw, 0), window - 1) }
    private var end: Int { min(max(endRaw, start), window - 1) }
    @AppStorage("groceryMeals") private var mealsRaw = "Breakfast,Lunch,Dinner"
    @AppStorage("groceryTicked") private var tickedRaw = ""
    @AppStorage("groceryTickedDate") private var tickedDate = ""

    private let mealOptions: [MealType] = [.breakfast, .lunch, .dinner]

    private var meals: Set<MealType> {
        Set(mealsRaw.split(separator: ",").compactMap { MealType(rawValue: String($0)) })
    }
    private var ticked: Set<String> {
        tickedDate == appState.todayString() ? Set(tickedRaw.split(separator: "|").map(String.init)) : []
    }
    private var items: [GroceryItem] { appState.groceryItems(start: start, days: end - start + 1, meals: meals) }

    var body: some View {
        let items = self.items
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                Text("Staples for the days you're shopping for.")
                    .font(LFont.body(14))
                    .foregroundColor(.lInk2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)

                rangeCard.padding(.top, 22)

                label("Which meals?").padding(.top, 22)
                mealToggles.padding(.top, 10)

                if !ticked.isEmpty {
                    Text("\(ticked.count) \(ticked.count == 1 ? "item" : "items") added to your kitchen")
                        .font(LFont.body(13))
                        .foregroundColor(Color.phase(named: "Follicular"))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.phase(named: "Follicular").opacity(0.10)))
                        .padding(.top, 16)
                        .transition(.opacity)
                }

                ForEach(GroceryAisle.allCases, id: \.self) { aisle in
                    let group = items.filter { $0.aisle == aisle }
                    if !group.isEmpty {
                        label(aisle.rawValue).padding(.top, 20)
                        VStack(spacing: 0) {
                            ForEach(Array(group.enumerated()), id: \.element.id) { i, item in
                                if i > 0 { EdgeRule() }
                                row(item)
                            }
                        }
                        .surface(radius: 18)
                        .padding(.top, 8)
                    }
                }

                Text("Ticked items move to your kitchen, so Today's recipes use what you bought.")
                    .font(LFont.body(12.5))
                    .foregroundColor(.lInk3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 20)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 32)
            .animation(.easeInOut(duration: 0.2), value: items.map(\.id))
        }
        .background(PaperBackground().ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground { PaperBackground() }
        .sensoryFeedback(.selection, trigger: tickedRaw)
    }

    // MARK: Header
    private var header: some View {
        HStack(spacing: 8) {
            Text("Grocery list")
                .font(LFont.displayRegular(30))
                .foregroundColor(.lInk)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            ShareLink(item: shareText) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.lInk)
                    .frame(width: 44, height: 44)
                    .raised(Circle())
            }
            .accessibilityLabel("Share list")
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.lInk)
                    .frame(width: 44, height: 44)
                    .raised(Circle())
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel("Close")
        }
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(LFont.mono(10))
            .tracking(1.4)
            .foregroundColor(.lInk3)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Range
    // The next seven days as one strip, each day a bar in its phase's color. Two handles mark
    // the first and last day of the shop: drag either, or tap a day to move the nearer one.
    private func date(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
    }

    private func phaseName(_ offset: Int) -> String {
        let length = max(appState.cycleLength, 1)
        return cyclePhase(day: (appState.cycleDay - 1 + offset) % length + 1, length: length).name
    }

    private func dayLabel(_ offset: Int) -> String {
        date(offset).formatted(.dateTime.weekday(.abbreviated).day())
    }

    private var rangeText: String {
        let n = end - start + 1
        return n == 1 ? dayLabel(start) : "\(dayLabel(start)) – \(dayLabel(end)) · \(n) days"
    }

    /// The phases the range covers, with how many days of each.
    private var rangePhases: [(name: String, days: Int)] {
        var out: [(name: String, days: Int)] = []
        for i in start...end {
            let p = phaseName(i)
            if let last = out.last, last.name == p { out[out.count - 1].days += 1 } else { out.append((p, 1)) }
        }
        return out
    }

    private var rangeCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("SHOPPING FOR")
                    .font(LFont.mono(10))
                    .tracking(1.4)
                    .foregroundColor(.lInk3)
                Spacer()
                Text(rangeText)
                    .font(LFont.body(14, weight: .medium))
                    .foregroundColor(.lInk)
                    .contentTransition(.numericText())
            }

            rangeStrip

            HStack(spacing: 12) {
                ForEach(rangePhases, id: \.name) { p in
                    HStack(spacing: 6) {
                        Circle().fill(Color.phase(named: p.name)).frame(width: 8, height: 8)
                        Text("\(p.name) · \(p.days) \(p.days == 1 ? "day" : "days")")
                            .font(LFont.body(12.5))
                            .foregroundColor(.lInk2)
                    }
                }
            }
        }
        .padding(16)
        .surface(radius: 18)
        .animation(.easeOut(duration: 0.15), value: start)
        .animation(.easeOut(duration: 0.15), value: end)
    }

    private var rangeStrip: some View {
        GeometryReader { g in
            let col = g.size.width / CGFloat(window)
            ZStack(alignment: .topLeading) {
                HStack(spacing: 0) {
                    ForEach(0..<window, id: \.self) { i in
                        let inRange = i >= start && i <= end
                        let phase = phaseName(i)
                        VStack(spacing: 6) {
                            Text(date(i).formatted(.dateTime.weekday(.abbreviated)))
                                .font(LFont.body(11.5))
                                .foregroundColor(inRange ? .lInk2 : .lInk3)
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(Color.phase(named: phase).opacity(inRange ? 1 : 0.22))
                                .frame(height: 14)
                                .padding(.horizontal, 1.5)
                                .frame(height: 28)
                            Text(date(i).formatted(.dateTime.day()))
                                .font(LFont.body(13, weight: i == 0 ? .semibold : .regular))
                                .underline(i == 0)
                                .foregroundColor(inRange ? .lInk : .lInk3)
                        }
                        .frame(width: col)
                    }
                }
                // The two handles sit on the bars, at the outer edges of the range.
                ForEach([start, end].indices, id: \.self) { k in
                    let x = k == 0 ? CGFloat(start) * col : CGFloat(end + 1) * col
                    Circle()
                        .fill(LinearGradient(colors: [.lRaisedTop, .lRaisedBottom], startPoint: .top, endPoint: .bottom))
                        .overlay(Circle().strokeBorder(Color.lInk.opacity(0.18), lineWidth: 1))
                        .shadow(color: .black.opacity(0.18), radius: 2, x: 0, y: 2)
                        .frame(width: 26, height: 26)
                        .position(x: min(max(x, 13), g.size.width - 13), y: 21 + 14)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let i = min(max(Int(v.location.x / col), 0), window - 1)
                if dragging == nil {
                    // Pick the nearer handle; between them, the nearer edge wins.
                    dragging = abs(i - start) <= abs(i - end) && !(i > end) ? .start : .end
                }
                switch dragging {
                case .start:
                    if i > end { startRaw = end; endRaw = i; dragging = .end } else { startRaw = i }
                case .end:
                    if i < start { endRaw = start; startRaw = i; dragging = .start } else { endRaw = i }
                case nil: break
                }
            }.onEnded { _ in dragging = nil })
        }
        .frame(height: 70)
        .sensoryFeedback(.selection, trigger: start)
        .sensoryFeedback(.selection, trigger: end)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Shopping for")
        .accessibilityValue(rangeText)
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: endRaw = min(end + 1, window - 1)
            case .decrement: endRaw = max(end - 1, start)
            @unknown default: break
            }
        }
        .accessibilityAction(named: "Start a day later") { startRaw = min(start + 1, end) }
        .accessibilityAction(named: "Start a day earlier") { startRaw = max(start - 1, 0) }
    }

    // MARK: Choices
    private var mealToggles: some View {
        HStack(spacing: 8) {
            ForEach(mealOptions) { m in
                let on = meals.contains(m)
                Button { toggleMeal(m) } label: {
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(on ? Color.lPlum : Color.clear)
                            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(on ? Color.lPlumEdge : Color.lInk.opacity(0.28), lineWidth: on ? 1 : 1.5))
                            .overlay {
                                if on {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(.lOnPlum)
                                }
                            }
                            .frame(width: 16, height: 16)
                        Text(m.rawValue)
                            .font(LFont.body(13, weight: on ? .medium : .regular))
                            .foregroundColor(.lInk)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .raised(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: mealsRaw)
    }

    /// At least one meal always stays on.
    private func toggleMeal(_ m: MealType) {
        var set = meals
        if set.contains(m) {
            guard set.count > 1 else { return }
            set.remove(m)
        } else {
            set.insert(m)
        }
        withAnimation(.easeInOut(duration: 0.15)) {
            mealsRaw = mealOptions.filter(set.contains).map(\.rawValue).joined(separator: ",")
        }
    }

    // MARK: Rows
    private func row(_ item: GroceryItem) -> some View {
        let on = ticked.contains(item.food.name)
        let phaseText = item.fromWeekday.map { "\(item.phase) · \($0)" } ?? item.phase
        return Button { toggle(item) } label: {
            HStack(spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    PaperBackground(phase: item.phase)
                    FoodImage(name: item.food.name, fallbackKind: item.food.icon, size: 36)
                        .shadow(color: Color(hex: "231F1B").opacity(0.2), radius: 2, x: 0, y: 2)
                        .offset(x: 6, y: 7)
                }
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.phase(named: item.phase).opacity(0.18), lineWidth: 1))
                .padding(.trailing, 6)

                Text(item.food.name)
                    .font(LFont.body(14.5))
                    .foregroundColor(on ? .lInk3 : .lInk)
                    .strikethrough(on, color: .lInk3)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                tag(phaseText, ink: Color.phase(named: item.phase), fill: Color.phaseBand(named: item.phase))
                tag(item.helps, ink: .lInk2, fill: Color.lInk.opacity(0.06))

                ZStack {
                    Circle()
                        .fill(on ? Color.lPlum : Color.clear)
                        .overlay(Circle().strokeBorder(on ? Color.lPlumEdge : Color.lInk.opacity(0.25), lineWidth: on ? 1 : 1.5))
                    if on {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.lOnPlum)
                    }
                }
                .frame(width: 22, height: 22)
                .padding(.leading, 6)
            }
            .opacity(on ? 0.6 : 1)
            .padding(.leading, 8)
            .padding(.trailing, 12)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.food.name), \(item.phase)\(item.fromWeekday.map { " from \($0)" } ?? ""), helps \(item.helps.lowercased())")
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityHint(on ? "Untick" : "Tick off and add to your kitchen")
    }

    private func tag(_ text: String, ink: Color, fill: Color) -> some View {
        Text(text.uppercased())
            .font(LFont.mono(9))
            .tracking(0.4)
            .foregroundColor(ink)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(fill))
    }

    /// Ticking adds the food to the kitchen list; unticking takes it back out.
    private func toggle(_ item: GroceryItem) {
        let name = item.food.name
        var set = ticked
        let kitchenName = name.lowercased()
        if set.contains(name) {
            set.remove(name)
            appState.kitchen.removeAll { $0.caseInsensitiveCompare(kitchenName) == .orderedSame }
        } else {
            set.insert(name)
            if !appState.kitchen.contains(where: { $0.caseInsensitiveCompare(kitchenName) == .orderedSame }) {
                appState.kitchen.append(kitchenName)
            }
        }
        withAnimation(.easeInOut(duration: 0.15)) {
            tickedDate = appState.todayString()
            tickedRaw = set.sorted().joined(separator: "|")
        }
    }

    // MARK: Share
    /// The unticked items as plain text, grouped by aisle.
    private var shareText: String {
        let items = self.items.filter { !ticked.contains($0.food.name) }
        var lines = ["Grocery list (Ona)"]
        for aisle in GroceryAisle.allCases {
            let group = items.filter { $0.aisle == aisle }
            guard !group.isEmpty else { continue }
            lines.append("")
            lines.append(aisle.rawValue)
            lines += group.map { "• \($0.food.name)" }
        }
        return lines.joined(separator: "\n")
    }
}
