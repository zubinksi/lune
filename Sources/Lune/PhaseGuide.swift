import Foundation

// MARK: - Phase nutrition guide
// What the Today screen shows: one headline focus chosen by mood, plus a few
// benefit rows ("Bloating", "Cravings"…) each with foods that deliver it.

/// A food Ona suggests. `tags` mark what dietary preferences rule it out.
struct GuideFood: Hashable {
    let name: String
    let icon: String            // FoodIconView kind: bowl, salmon, leaf, seed, cup, fruit
    var tags: Set<FoodTag> = []
}

enum FoodTag: Hashable { case meat, fish, egg, dairy, nut, gluten, highFODMAP }

enum FocusKind: String, CaseIterable {
    case lead       // the phase's own priority (shown when steady or no mood)
    case debloat
    case energy
    case comfort
    case cravings
}

struct NutritionFocus {
    let kind: FocusKind
    let headline: String        // "A de-bloat day"
    let why: String             // one sentence
    let rowTitle: String        // "Bloating"
    let nutrient: String        // "potassium, fibre"
    let foods: [GuideFood]      // in priority order; more than 3 so diet filters still leave 3
}

struct PhaseGuide {
    let focuses: [FocusKind: NutritionFocus]
    let goEasy: String          // "salty snacks, caffeine and sugar"

    /// Mood picks the headline: Bloated → de-bloat, Tired → energy, Tender → comfort, otherwise the phase's lead.
    func headline(forMood mood: String?) -> NutritionFocus {
        let kind: FocusKind
        switch mood {
        case "Bloated": kind = .debloat
        case "Tired":   kind = .energy
        case "Tender":  kind = .comfort
        default:        kind = .lead
        }
        return focuses[kind] ?? focuses[.lead]!
    }

    /// The other benefits, never repeating the headline.
    func rows(excluding headline: NutritionFocus, limit: Int = 3) -> [NutritionFocus] {
        let order: [FocusKind] = [.lead, .cravings, .debloat, .comfort, .energy]
        return order.filter { $0 != headline.kind }.compactMap { focuses[$0] }.prefix(limit).map { $0 }
    }
}

extension NutritionFocus {
    /// Foods that fit the user's dietary preferences, best first.
    func foods(for diet: [String], limit: Int = 3) -> [GuideFood] {
        let excluded = excludedTags(for: diet)
        let fitting = foods.filter { $0.tags.isDisjoint(with: excluded) }
        return Array((fitting.isEmpty ? foods : fitting).prefix(limit))
    }
}

/// Maps the onboarding diet choices to the food tags they rule out.
func excludedTags(for diet: [String]) -> Set<FoodTag> {
    var out: Set<FoodTag> = []
    for d in diet {
        switch d {
        case "Vegetarian":  out.formUnion([.meat, .fish])
        case "Vegan":       out.formUnion([.meat, .fish, .egg, .dairy])
        case "Pescatarian": out.insert(.meat)
        case "No dairy":    out.insert(.dairy)
        case "No nuts":     out.insert(.nut)
        case "Gluten-free": out.insert(.gluten)
        case "No eggs":     out.insert(.egg)
        case "Low FODMAP":  out.insert(.highFODMAP)
        default: break
        }
    }
    return out
}

// MARK: - Content

private func food(_ name: String, _ icon: String, _ tags: FoodTag...) -> GuideFood {
    GuideFood(name: name, icon: icon, tags: Set(tags))
}

private let headlineDebloat = "A de-bloat day"
private let headlineEnergy  = "An energy day"
private let headlineComfort = "A gentle day"

let phaseGuides: [String: PhaseGuide] = [
    "Menstrual": PhaseGuide(focuses: [
        .lead: NutritionFocus(kind: .lead, headline: "An iron day",
            why: "Replaces what bleeding takes, with warmth to ease cramps.",
            rowTitle: "Iron & warmth", nutrient: "iron, vitamin C",
            foods: [food("Lentils", "bowl", .highFODMAP), food("Spinach", "leaf"), food("Bone broth", "cup", .meat),
                    food("Pumpkin seeds", "seed"), food("Beetroot", "fruit")]),
        .debloat: NutritionFocus(kind: .debloat, headline: headlineDebloat,
            why: "Warm, gentle foods settle a sore, puffy belly.",
            rowTitle: "Bloating", nutrient: "potassium, ginger",
            foods: [food("Ginger", "leaf"), food("Fennel", "leaf"), food("Peppermint tea", "cup"),
                    food("Banana", "fruit"), food("Cucumber", "leaf")]),
        .energy: NutritionFocus(kind: .energy, headline: headlineEnergy,
            why: "Iron and slow carbs lift period fatigue.",
            rowTitle: "Low energy", nutrient: "iron, B12",
            foods: [food("Eggs", "bowl", .egg), food("Oats", "bowl", .gluten), food("Spinach", "leaf"),
                    food("Salmon", "salmon", .fish), food("Quinoa", "bowl"), food("Pumpkin seeds", "seed")]),
        .comfort: NutritionFocus(kind: .comfort, headline: headlineComfort,
            why: "Omega-3s and magnesium soften cramps and low mood.",
            rowTitle: "Cramps & mood", nutrient: "omega-3, magnesium",
            foods: [food("Salmon", "salmon", .fish), food("Walnuts", "seed", .nut), food("Chia seeds", "seed"),
                    food("Dark chocolate", "seed"), food("Turmeric", "cup")]),
        .cravings: NutritionFocus(kind: .cravings, headline: "A steady day",
            why: "Slow carbs keep blood sugar and cravings even.",
            rowTitle: "Cravings", nutrient: "slow carbs",
            foods: [food("Sweet potato", "bowl"), food("Dates", "fruit"), food("Oats", "bowl", .gluten),
                    food("Brown rice", "bowl")]),
    ], goEasy: "iced drinks, extra caffeine and salty food"),

    "Follicular": PhaseGuide(focuses: [
        .lead: NutritionFocus(kind: .lead, headline: "A fresh-start day",
            why: "Light protein and fermented foods support rising estrogen.",
            rowTitle: "Energy & gut", nutrient: "protein, probiotics",
            foods: [food("Eggs", "bowl", .egg), food("Kimchi", "leaf"), food("Greek yoghurt", "cup", .dairy),
                    food("Broccoli", "leaf"), food("Flax seeds", "seed"), food("Tofu", "bowl")]),
        .debloat: NutritionFocus(kind: .debloat, headline: headlineDebloat,
            why: "Probiotics and water-rich veg keep things moving.",
            rowTitle: "Bloating", nutrient: "probiotics, fibre",
            foods: [food("Cucumber", "leaf"), food("Kefir", "cup", .dairy), food("Ginger", "leaf"),
                    food("Fennel", "leaf"), food("Kiwi", "fruit")]),
        .energy: NutritionFocus(kind: .energy, headline: headlineEnergy,
            why: "Lean protein fuels your rising energy.",
            rowTitle: "Low energy", nutrient: "protein, B vitamins",
            foods: [food("Chicken", "bowl", .meat), food("Eggs", "bowl", .egg), food("Quinoa", "bowl"),
                    food("Tofu", "bowl"), food("Edamame", "seed")]),
        .comfort: NutritionFocus(kind: .comfort, headline: headlineComfort,
            why: "B vitamins and greens steady a wobbly mood.",
            rowTitle: "Low mood", nutrient: "B vitamins, folate",
            foods: [food("Salmon", "salmon", .fish), food("Leafy greens", "leaf"), food("Avocado", "fruit"),
                    food("Sunflower seeds", "seed"), food("Lentils", "bowl", .highFODMAP)]),
        .cravings: NutritionFocus(kind: .cravings, headline: "A steady day",
            why: "Fibre and fruit keep energy and cravings even.",
            rowTitle: "Cravings", nutrient: "fibre, slow carbs",
            foods: [food("Berries", "fruit"), food("Oats", "bowl", .gluten), food("Citrus", "fruit"),
                    food("Sourdough", "bowl", .gluten), food("Brown rice", "bowl")]),
    ], goEasy: "heavy fried food and refined sugar"),

    "Ovulatory": PhaseGuide(focuses: [
        .lead: NutritionFocus(kind: .lead, headline: "A fibre day",
            why: "Fibre and antioxidants help clear the estrogen peak.",
            rowTitle: "Fibre & antioxidants", nutrient: "fibre, antioxidants",
            foods: [food("Berries", "fruit"), food("Flax seeds", "seed"), food("Quinoa", "bowl"),
                    food("Rocket", "leaf"), food("Chickpeas", "bowl", .highFODMAP)]),
        .debloat: NutritionFocus(kind: .debloat, headline: headlineDebloat,
            why: "Cooling, water-rich foods ease peak-cycle puffiness.",
            rowTitle: "Bloating", nutrient: "potassium, water",
            foods: [food("Cucumber", "leaf"), food("Fennel", "leaf"), food("Ginger", "leaf"),
                    food("Celery", "leaf"), food("Kiwi", "fruit")]),
        .energy: NutritionFocus(kind: .energy, headline: headlineEnergy,
            why: "Zinc and protein keep your peak energy steady.",
            rowTitle: "Low energy", nutrient: "zinc, protein",
            foods: [food("Pumpkin seeds", "seed"), food("Salmon", "salmon", .fish), food("Eggs", "bowl", .egg),
                    food("Quinoa", "bowl"), food("Chickpeas", "bowl", .highFODMAP), food("Tofu", "bowl")]),
        .comfort: NutritionFocus(kind: .comfort, headline: headlineComfort,
            why: "Antioxidants and omega-3s calm a busy mind.",
            rowTitle: "Low mood", nutrient: "omega-3, antioxidants",
            foods: [food("Salmon", "salmon", .fish), food("Berries", "fruit"), food("Walnuts", "seed", .nut),
                    food("Avocado", "fruit"), food("Leafy greens", "leaf")]),
        .cravings: NutritionFocus(kind: .cravings, headline: "A steady day",
            why: "Fruit and whole grains satisfy without the crash.",
            rowTitle: "Cravings", nutrient: "fibre, natural sugars",
            foods: [food("Berries", "fruit"), food("Figs", "fruit"), food("Quinoa", "bowl"),
                    food("Corn", "bowl")]),
    ], goEasy: "heavy, rich meals and alcohol"),

    "Luteal": PhaseGuide(focuses: [
        .lead: NutritionFocus(kind: .lead, headline: "A magnesium day",
            why: "Eases cramps and sleep as progesterone peaks.",
            rowTitle: "Cramps & sleep", nutrient: "magnesium",
            foods: [food("Pumpkin seeds", "seed"), food("Leafy greens", "leaf"), food("Dark chocolate", "seed"),
                    food("Almonds", "seed", .nut), food("Avocado", "fruit")]),
        .debloat: NutritionFocus(kind: .debloat, headline: headlineDebloat,
            why: "Potassium and warming spices ease water retention.",
            rowTitle: "Bloating", nutrient: "potassium, fibre",
            foods: [food("Fennel", "leaf"), food("Ginger", "leaf"), food("Cucumber", "leaf"),
                    food("Banana", "fruit"), food("Celery", "leaf")]),
        .energy: NutritionFocus(kind: .energy, headline: headlineEnergy,
            why: "Iron and protein lift the late-cycle slump.",
            rowTitle: "Low energy", nutrient: "iron, protein",
            foods: [food("Lentils", "bowl", .highFODMAP), food("Eggs", "bowl", .egg), food("Spinach", "leaf"),
                    food("Turkey", "bowl", .meat), food("Quinoa", "bowl"), food("Pumpkin seeds", "seed")]),
        .comfort: NutritionFocus(kind: .comfort, headline: headlineComfort,
            why: "B6 and calcium soften mood swings and PMS.",
            rowTitle: "Low mood", nutrient: "B6, calcium",
            foods: [food("Salmon", "salmon", .fish), food("Chickpeas", "bowl", .highFODMAP), food("Oats", "bowl", .gluten),
                    food("Yoghurt", "cup", .dairy), food("Tofu", "bowl"), food("Banana", "fruit"), food("Sunflower seeds", "seed")]),
        .cravings: NutritionFocus(kind: .cravings, headline: "A steady day",
            why: "Slow carbs keep blood sugar and cravings even.",
            rowTitle: "Cravings", nutrient: "slow carbs",
            foods: [food("Sweet potato", "bowl"), food("Oats", "bowl", .gluten), food("Dates", "fruit"),
                    food("Brown rice", "bowl")]),
    ], goEasy: "salty snacks, caffeine and sugar"),
]

// MARK: - Cycle timing

/// Day each phase starts on (matches `cyclePhase(day:length:)`).
private let phaseStarts: [(name: String, start: Int)] = [
    ("Menstrual", 1), ("Follicular", 6), ("Ovulatory", 14), ("Luteal", 17),
]

/// The next phase and how many days until it starts.
func nextPhase(after day: Int, length: Int) -> (name: String, inDays: Int) {
    if let next = phaseStarts.first(where: { $0.start > day }) {
        return (next.name, next.start - day)
    }
    return ("Menstrual", max(1, length - day + 1))
}
