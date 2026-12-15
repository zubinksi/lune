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
    "Greek yoghurt": .init(aisle: .fridge, meals: [B]),
    "Kefir": .init(aisle: .fridge, meals: [B]),
    "Kimchi": .init(aisle: .fridge, meals: [L, D]),
    "Kiwi": .init(aisle: .produce, meals: [B]),
    "Leafy greens": .init(aisle: .produce, meals: [L, D]),
    "Lentils": .init(aisle: .pantry, meals: [L, D]),
    "Oats": .init(aisle: .pantry, meals: [B]),
    "Peppermint tea": .init(aisle: .pantry, meals: [B, L, D]),
    "Pumpkin seeds": .init(aisle: .pantry, meals: [B, L]),
    "Quinoa": .init(aisle: .pantry, meals: [L, D]),
    "Rocket": .init(aisle: .produce, meals: [L]),
    "Salmon": .init(aisle: .protein, meals: [L, D]),
    "Sourdough": .init(aisle: .pantry, meals: [B, L]),
    "Spinach": .init(aisle: .produce, meals: [L, D]),
    "Sunflower seeds": .init(aisle: .pantry, meals: [B, L]),
    "Sweet potato": .init(aisle: .produce, meals: [L, D]),
    "Tofu": .init(aisle: .protein, meals: [L, D]),
    "Turkey": .init(aisle: .protein, meals: [L, D]),
    "Turmeric": .init(aisle: .pantry, meals: [L, D]),
    "Walnuts": .init(aisle: .pantry, meals: [B, L]),
    "Yoghurt": .init(aisle: .fridge, meals: [B]),
]

/// The short "what it helps" tag for a benefit row.
private func helpsTag(_ rowTitle: String) -> String {
    switch rowTitle {
    case "Cramps & mood", "Cramps & sleep": return "Cramps"
    case "Energy & gut", "Low energy":      return "Energy"
    case "Fibre & antioxidants":            return "Gut"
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
    /// first phase that suggests it.
    func groceryItems(days: Int, meals: Set<MealType>) -> [GroceryItem] {
        let cal = Calendar.current
        let weekday = DateFormatter()
        weekday.dateFormat = "EEE"

        // Group the days into runs of the same phase.
        var runs: [(phase: String, from: Int, count: Int)] = []
        for i in 0..<max(days, 1) {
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

    // Kept between visits; ticks clear on a new day.
    @AppStorage("groceryDays") private var days = 5
    @AppStorage("groceryMeals") private var mealsRaw = "Breakfast,Lunch,Dinner"
    @AppStorage("groceryTicked") private var tickedRaw = ""
    @AppStorage("groceryTickedDate") private var tickedDate = ""

    private let dayOptions = [1, 3, 5, 7]
    private let mealOptions: [MealType] = [.breakfast, .lunch, .dinner]

    private var meals: Set<MealType> {
        Set(mealsRaw.split(separator: ",").compactMap { MealType(rawValue: String($0)) })
    }
    private var ticked: Set<String> {
        tickedDate == appState.todayString() ? Set(tickedRaw.split(separator: "|").map(String.init)) : []
    }
    private var items: [GroceryItem] { appState.groceryItems(days: days, meals: meals) }

    var body: some View {
        let items = self.items
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                Text("Staples for the days ahead. Pair them with whatever else you're buying.")
                    .font(LFont.body(14))
                    .foregroundColor(.lInk2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)

                label("How many days?").padding(.top, 24)
                dayPicker.padding(.top, 10)

                label("Which meals?").padding(.top, 24)
                mealToggles.padding(.top, 10)

                spanStrip.padding(.top, 24)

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

    // MARK: Choices
    private var dayPicker: some View {
        HStack(spacing: 4) {
            ForEach(dayOptions, id: \.self) { n in
                let selected = days == n
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { days = n }
                } label: {
                    Text("\(n) \(n == 1 ? "day" : "days")")
                        .font(LFont.body(13, weight: selected ? .medium : .regular))
                        .foregroundColor(selected ? .lInk : .lInk2)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if selected { RaisedBackground(shape: RoundedRectangle(cornerRadius: 10, style: .continuous)) }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color.lCream2.shadow(.inner(color: .black.opacity(0.10), radius: 2, x: 0, y: 1))))
        .sensoryFeedback(.selection, trigger: days)
    }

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

    // MARK: Span
    /// The days covered, coloured by phase, and the phases they cross.
    private var spanStrip: some View {
        let length = max(appState.cycleLength, 1)
        let dayNumbers = (0..<days).map { (appState.cycleDay - 1 + $0) % length + 1 }
        let phases = dayNumbers.map { cyclePhase(day: $0, length: length).name }
        var names: [String] = []
        for p in phases where names.last != p { names.append(p) }
        let range = days == 1 ? "Day \(dayNumbers[0])" : "Day \(dayNumbers.first!)–\(dayNumbers.last!)"
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 3) {
                ForEach(Array(phases.enumerated()), id: \.offset) { i, p in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Color.phase(named: p).opacity(i == 0 ? 1 : 0.45))
                        .frame(height: 6)
                }
            }
            Text("\(range) · \(names.joined(separator: ", "))".uppercased())
                .font(LFont.mono(10.5))
                .tracking(0.8)
                .foregroundColor(.lInk3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(range), \(names.joined(separator: ", "))")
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
