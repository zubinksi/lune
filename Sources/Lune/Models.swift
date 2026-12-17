import Foundation

// MARK: - Profile
struct Profile: Codable {
    var diet: [String] = []
    var cookingStyles: [String] = []
    var cookingStyleNotes: String = ""
    var healthKitConnected: Bool = false
    var manualCycleLength: Int = 28
    var referencePeriodDate: Date? = nil
}

// MARK: - Cycle
struct CycleHistory: Codable, Identifiable {
    var id = UUID()
    var startDate: Date
    var length: Int
}

// MARK: - Daily Log
struct DailyLog: Codable {
    var mood: String? = nil          // Steady | Tender | Tired | Bright | Bloated
    var hydration: Int = 0           // 0–8
    var symptomLog: [String: String] = [:]  // symptomName → Worse|Same|Better
}

// MARK: - Recipe
struct Recipe: Codable, Identifiable {
    var id = UUID()
    var name: String
    var time: String
    var why: String
    var ingredients: [String]
    var steps: [String]
    var icon: String
    var saved: Bool = false
    var phase: String = ""
}

// MARK: - Cycle Phase
struct CyclePhaseInfo {
    let name: String
    let phase: Double   // 0..1 moon phase
    let color: String   // hex
}

/// Where each phase falls in a cycle of this length, in order. Ovulation sits about 14 days
/// before the next period, so a longer cycle mostly lengthens Follicular; 28 days gives the
/// textbook 1–5, 6–13, 14–16, 17–28.
func phaseRanges(length: Int) -> [(name: String, range: ClosedRange<Int>)] {
    let total = min(max(length, 21), 45)
    let ovulation = max(total - 14, 7)
    let luteal = ovulation + 3
    return [
        ("Menstrual", 1...5),
        ("Follicular", 6...(ovulation - 1)),
        ("Ovulatory", ovulation...(luteal - 1)),
        ("Luteal", luteal...max(total, luteal)),
    ]
}

/// The phase range by name, for a cycle of this length.
func phaseRange(_ name: String, length: Int) -> ClosedRange<Int> {
    phaseRanges(length: length).first { $0.name == name }?.range ?? 1...5
}

func cyclePhase(day: Int, length: Int = 28) -> CyclePhaseInfo {
    let ranges = phaseRanges(length: length)
    let follicular = ranges[1].range, ovulatory = ranges[2].range, luteal = ranges[3].range
    if day <= 5 {
        return CyclePhaseInfo(
            name: "Menstrual",
            phase: Double(max(day, 1) - 1) * 0.01,
            color: "#9a4a3e"
        )
    } else if day <= follicular.upperBound {
        return CyclePhaseInfo(
            name: "Follicular",
            phase: 0.08 + (Double(day - 6) / Double(follicular.count)) * 0.34,
            color: "#8a9a7a"
        )
    } else if day <= ovulatory.upperBound {
        return CyclePhaseInfo(
            name: "Ovulatory",
            phase: 0.5,
            color: "#c9856b"
        )
    } else {
        let progress = Double(day - luteal.lowerBound) / Double(max(luteal.count - 1, 1))
        return CyclePhaseInfo(
            name: "Luteal",
            phase: 0.55 + min(progress, 1) * 0.4,
            color: "#b67a5e"
        )
    }
}

let phaseExplainer: [String: String] = [
    "Menstrual": "Your body is shedding and resetting — a time for warmth and replenishment.",
    "Follicular": "Estrogen is rising and so is your energy — a good time to build and experiment.",
    "Ovulatory": "Peak energy and warmth — cooling, fiber-rich foods help you stay balanced.",
    "Luteal": "Progesterone is climbing — magnesium-rich foods and warming spices help you ride the wave.",
]

let phaseFoods: [String: [String]] = [
    "Menstrual": ["dark leafy greens", "lentils", "ginger", "dark chocolate", "bone broth"],
    "Follicular": ["eggs", "light greens", "fermented foods", "seeds", "lean protein"],
    "Ovulatory": ["berries", "flax seeds", "cucumber", "quinoa", "turmeric"],
    "Luteal": ["pumpkin seeds", "dark leafy greens", "sweet potato", "salmon", "ginger", "dark chocolate"],
]

let phaseTaglines: [String: String] = [
    "Menstrual":  "Rest & replenish",
    "Follicular": "Build & explore",
    "Ovulatory":  "Peak & radiate",
    "Luteal":     "Magnesium & warmth",
]

let seasonTaglines: [String: String] = [
    "spring": "light & verdant",
    "summer": "warm & abundant",
    "autumn": "earthy & cooling",
    "winter": "cold & restorative",
]

struct PhaseDetail {
    let days: String
    let hormones: String
    let youMightNotice: [String]
    let nutritionFocus: String
}

let phaseDetails: [String: PhaseDetail] = [
    "Menstrual": PhaseDetail(
        days: "Days 1–5",
        hormones: "Estrogen and progesterone drop to their lowest, and the lining sheds. Your body is clearing the slate for a new cycle.",
        youMightNotice: [
            "Cramps or a low back ache",
            "Tiredness and a pull toward rest",
            "Feeling more sensitive",
        ],
        nutritionFocus: "Bleeding takes iron, so leafy greens, lentils and broth put it back. Ginger and turmeric calm the inflammation behind cramps, and warm, soft meals are easier on a tender body than raw or cold ones."
    ),
    "Follicular": PhaseDetail(
        days: "Days 6–13",
        hormones: "Estrogen climbs as a new egg matures, lifting energy, mood and focus.",
        youMightNotice: [
            "Rising energy and motivation",
            "A clearer, brighter headspace",
            "More appetite for new things",
        ],
        nutritionFocus: "Your body is building. Eggs and tofu give it protein for the upswing, fermented foods like kimchi and yogurt help your gut clear estrogen, and flax adds the fats your hormones are made from."
    ),
    "Ovulatory": PhaseDetail(
        days: "Days 14–16",
        hormones: "An LH surge releases the egg. Estrogen peaks and you run a little warmer.",
        youMightNotice: [
            "Peak energy and confidence",
            "Feeling warmer",
            "A higher libido",
        ],
        nutritionFocus: "Fiber carries spent estrogen out, and antioxidant-rich berries and quinoa support your liver while it works. Cucumber and other water-rich foods cool you as your temperature rises."
    ),
    "Luteal": PhaseDetail(
        days: "Days 17–28",
        hormones: "Progesterone rises, then both hormones fall in the last days, which is what brings PMS.",
        youMightNotice: [
            "Slower energy",
            "Bloating",
            "Cravings, especially carbs",
            "Mood swings near the end",
        ],
        nutritionFocus: "Magnesium in pumpkin seeds, dark chocolate and greens eases cramps and helps you sleep. Slow carbs like sweet potato keep blood sugar and serotonin steady, and omega-3s in salmon soften mood dips."
    ),
]

// MARK: - Recipe generator
enum MealType: String, CaseIterable, Identifiable {
    case breakfast = "Breakfast"
    case lunch = "Lunch"
    case dinner = "Dinner"
    case snack = "Snack"
    var id: String { rawValue }

    /// The meal that fits the time of day.
    static func forCurrentTime(_ date: Date = Date()) -> MealType {
        switch Calendar.current.component(.hour, from: date) {
        case 4..<11:  return .breakfast
        case 11..<15: return .lunch
        case 15..<17: return .snack
        default:      return .dinner
        }
    }

    /// Results title: "Three dinners for tonight".
    var resultsTitle: String {
        switch self {
        case .breakfast: return "Three breakfasts"
        case .lunch:     return "Three lunches"
        case .dinner:    return "Three dinners for tonight"
        case .snack:     return "Three snacks"
        }
    }
}

struct RecipeRequest: Equatable {
    var meal: MealType
    var include: [String]       // foods tapped on Today
    var onHand: [String]        // the kitchen list
    var notes: String
    var servings: Int
}
