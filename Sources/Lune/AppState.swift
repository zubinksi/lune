import SwiftUI
import Combine

enum AppScreen: String {
    case connect
    case signupSymptoms
    case signupDiet
    case signupCookingStyle
    case home
}

@MainActor
class AppState: ObservableObject {
    @Published var screen: AppScreen = .connect

    @Published var profile = Profile()

    @Published var cycleDay: Int = 1
    @Published var cycleLength: Int = 28
    @Published var healthKitLoading: Bool = false
    @Published var healthKitError: String? = nil

    @Published var dailyLog = DailyLog()
    @Published var savedRecipes: [Recipe] = []

    // Recipe generator
    @Published var kitchen: [String] = []              // ingredients she has on hand, kept between visits
    @Published var recentRecipeNames: [String] = []    // so new ideas don't repeat recent ones

    // Today's recipes: breakfast, lunch and dinner, made once per day for each focus
    // (phase + mood) so switching moods back and forth doesn't ask again.
    @Published var todayMeals: [String: [Recipe]] = [:]
    @Published var todayMealsLoading: Set<String> = []
    @Published var todayMealsFailed: Set<String> = []
    private var todayMealsDate: String = ""

    private let defaults = UserDefaults.standard
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var cancellables = Set<AnyCancellable>()

    init() {
        load()
        objectWillChange
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.save() }
            .store(in: &cancellables)
    }

    var phaseInfo: CyclePhaseInfo {
        cyclePhase(day: cycleDay, length: cycleLength)
    }

    var phaseGuide: PhaseGuide {
        phaseGuides[phaseInfo.name] ?? phaseGuides["Luteal"]!
    }

    var savedForCurrentPhase: [Recipe] {
        savedRecipes.filter { $0.phase == phaseInfo.name }
    }

    var aiEnabled: Bool {
        let hasProxy = !ProxyConfig.proxyURL.contains("your-subdomain")
        let hasKey = !(UserDefaults.standard.string(forKey: "anthropicAPIKey") ?? "").isEmpty
        return hasProxy || hasKey
    }

    // MARK: - Persistence

    func computeCycleDayFromManual() {
        guard !profile.healthKitConnected else { return }
        let length = max(profile.manualCycleLength, 1)
        cycleLength = length
        guard let refDate = profile.referencePeriodDate else { return }
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let ref = cal.startOfDay(for: refDate)
        let days = cal.dateComponents([.day], from: ref, to: today).day ?? 0
        guard days >= 0 else { return }
        cycleDay = (days % length) + 1
    }

    func setManualCycle(referenceDate: Date, length: Int) {
        profile.referencePeriodDate = referenceDate
        profile.manualCycleLength = length
        computeCycleDayFromManual()
        advance()
    }

    private func load() {
        if let data = defaults.data(forKey: "profile"),
           let p = try? decoder.decode(Profile.self, from: data) {
            profile = p
        }

        if let raw = defaults.string(forKey: "screen") {
            // The name step was removed; anyone saved on it resumes on the step before.
            if let s = AppScreen(rawValue: raw == "signupNotes" ? "signupCookingStyle" : raw) {
                screen = s
            }
        }

        let today = todayString()

        // DailyLog resets each calendar day
        if defaults.string(forKey: "dailyLogDate") == today,
           let data = defaults.data(forKey: "dailyLog"),
           let log = try? decoder.decode(DailyLog.self, from: data) {
            dailyLog = log
        }

        if let data = defaults.data(forKey: "savedRecipes"),
           let recipes = try? decoder.decode([Recipe].self, from: data) {
            savedRecipes = recipes
        }

        if let data = defaults.data(forKey: "kitchen"),
           let items = try? decoder.decode([String].self, from: data) {
            kitchen = items
        }

        // The old daily three-meal plan is gone; drop what it stored.
        for key in ["dailyNourishment", "nourishmentDate", "dailySummary"] {
            defaults.removeObject(forKey: key)
        }

        if defaults.string(forKey: "todayMealsDate") == today,
           let data = defaults.data(forKey: "todayMeals"),
           let meals = try? decoder.decode([String: [Recipe]].self, from: data) {
            todayMeals = meals
            todayMealsDate = today
        }

        if let data = defaults.data(forKey: "recentRecipeNames"),
           let names = try? decoder.decode([String].self, from: data) {
            recentRecipeNames = names
        }

        if profile.referencePeriodDate != nil && !profile.healthKitConnected {
            computeCycleDayFromManual()
        } else {
            let d = defaults.integer(forKey: "cycleDay")
            cycleDay = d > 0 ? d : 1
            let l = defaults.integer(forKey: "cycleLength")
            cycleLength = l > 0 ? l : 28
        }
    }

    private func save() {
        if let data = try? encoder.encode(profile) {
            defaults.set(data, forKey: "profile")
        }
        defaults.set(screen.rawValue, forKey: "screen")
        if let data = try? encoder.encode(dailyLog) {
            defaults.set(data, forKey: "dailyLog")
            defaults.set(todayString(), forKey: "dailyLogDate")
        }
        if let data = try? encoder.encode(savedRecipes) {
            defaults.set(data, forKey: "savedRecipes")
        }
        if let data = try? encoder.encode(kitchen) {
            defaults.set(data, forKey: "kitchen")
        }
        if let data = try? encoder.encode(todayMeals) {
            defaults.set(data, forKey: "todayMeals")
            defaults.set(todayMealsDate, forKey: "todayMealsDate")
        }
        if let data = try? encoder.encode(recentRecipeNames) {
            defaults.set(data, forKey: "recentRecipeNames")
        }
        defaults.set(cycleDay, forKey: "cycleDay")
        defaults.set(cycleLength, forKey: "cycleLength")
    }

    func todayString() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    func currentSeason() -> String {
        switch Calendar.current.component(.month, from: Date()) {
        case 3:  return "early spring"
        case 4:  return "mid spring"
        case 5:  return "late spring"
        case 6:  return "early summer"
        case 7:  return "mid summer"
        case 8:  return "late summer"
        case 9:  return "early autumn"
        case 10: return "mid autumn"
        case 11: return "late autumn"
        case 12: return "early winter"
        case 1:  return "mid winter"
        case 2:  return "late winter"
        default: return "spring"
        }
    }

    // MARK: - Recipe generator

    /// Asks Ona for three recipes built around this phase's focus foods.
    /// `avoid` lists names already shown, so "More ideas" gives new ones.
    func generateRecipes(_ request: RecipeRequest, avoid: [String] = []) async throws -> [GeneratedRecipeData] {
        let phase = phaseInfo
        let guide = phaseGuide
        let diet = profile.diet
        let headline = guide.headline(forMood: dailyLog.mood)
        let focusFoods = ([headline] + guide.rows(excluding: headline))
            .flatMap { $0.foods(for: diet, limit: 3).map { $0.name.lowercased() } }

        let symptoms = profile.symptoms.isEmpty ? "none" : profile.symptoms.joined(separator: ", ")
        let dietText = diet.isEmpty ? "no restrictions" : diet.joined(separator: ", ")
        let cookingStyles = profile.cookingStyles.isEmpty ? "no preference" : profile.cookingStyles.joined(separator: ", ")
        let cookingStyleNotes = profile.cookingStyleNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        let mood = dailyLog.mood ?? "not logged"
        let notes = request.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let avoidNames = Array((avoid + recentRecipeNames).prefix(20))

        var context = """
        - Phase: \(phase.name), day \(cycleDay) of \(cycleLength). Today's focus: \(headline.headline.lowercased()) (\(headline.nutrient)).
        - Phase focus foods to draw on: \(focusFoods.joined(separator: ", "))
        - Season: \(currentSeason()), favour what's in season
        - How she feels: \(mood)
        - Symptoms to address: \(symptoms)
        - Dietary preferences (must respect): \(dietText)
        - Cooking style & flavour profile: \(cookingStyles)\(cookingStyleNotes.isEmpty ? "" : ". Additional: \(cookingStyleNotes)")
        - Meal: \(request.meal.rawValue.lowercased()), \(request.servings) serving\(request.servings == 1 ? "" : "s")
        - Go easy on: \(guide.goEasy)
        """
        if !request.include.isEmpty {
            context += "\n- She wants to include: \(request.include.joined(separator: ", "))"
        }
        if !request.onHand.isEmpty {
            context += "\n- In her kitchen: \(request.onHand.joined(separator: ", ")). Use these where they fit; buying a few extras is fine."
        }
        if !notes.isEmpty {
            context += "\n- Her notes: \"\(notes)\""
        }
        if !avoidNames.isEmpty {
            context += "\n- Don't repeat these recent recipes: \(avoidNames.joined(separator: ", "))"
        }

        let prompt = """
        You are Ona, a warm, knowledgeable nutritionist who designs meals around the menstrual cycle.

        Suggest exactly 3 different \(request.meal.rawValue.lowercased()) recipes. Each should be doable in about 30 minutes or less and built around the phase focus foods.

        Context:
        \(context)

        Quantities are for \(request.servings) serving\(request.servings == 1 ? "" : "s"): main components in substantive amounts (e.g. 80 g, ½ cup, 1 fillet), oils and spices in proportionally smaller ones (1 tbsp, ½ tsp).

        Respond with ONLY a valid JSON object: no prose, no markdown, no code fences.

        {
          "recipes": [
            {
              "name": "short evocative name (max 6 words)",
              "time": "e.g. 25 min",
              "why": "ONE warm sentence (max 18 words) tying it to her phase and how she feels",
              "nutrients": ["1-3 phase nutrients it delivers, e.g. Magnesium, Omega-3, Slow carbs"],
              "uses": ["items from her kitchen it uses, exactly as she wrote them; [] if none"],
              "needs": ["1-3 main ingredients she would need to buy; [] if none"],
              "icon": "one of: bowl, salmon, leaf, seed, cup, fruit",
              "ingredients": ["6-9 lines, each 'quantity unit ingredient'"],
              "steps": ["3-5 brief steps, one sentence each"]
            }
          ]
        }
        """

        let text = try await callAnthropic(prompt: prompt)
        let recipes = try decodeGeneratedRecipes(text)
        recentRecipeNames = Array((recipes.map(\.name) + recentRecipeNames).prefix(21))
        return recipes
    }

    // MARK: - Today's recipes

    /// Which set of meals fits right now: one per phase and focus.
    var todayMealsKey: String {
        "\(phaseInfo.name)-\(phaseGuide.headline(forMood: dailyLog.mood).kind.rawValue)"
    }

    /// Starts a new day if the date has changed while the app stayed open: the mood
    /// question is asked again and yesterday's meals are dropped.
    func rollOverIfNewDay() {
        let today = todayString()
        guard todayMealsDate != today else { return }
        if !todayMealsDate.isEmpty { dailyLog = DailyLog() }
        todayMeals = [:]
        todayMealsFailed = []
        todayMealsDate = today
    }

    /// Makes today's breakfast, lunch and dinner for the current focus, unless they exist.
    func loadTodayMeals(retry: Bool = false) async {
        rollOverIfNewDay()
        guard aiEnabled else { return }
        let key = todayMealsKey
        if todayMeals[key] != nil || todayMealsLoading.contains(key) { return }
        if todayMealsFailed.contains(key) && !retry { return }
        todayMealsLoading.insert(key)
        todayMealsFailed.remove(key)
        do {
            let meals = try await generateDayMeals()
            todayMeals[key] = meals
        } catch {
            todayMealsFailed.insert(key)
        }
        todayMealsLoading.remove(key)
    }

    private func generateDayMeals() async throws -> [Recipe] {
        let phase = phaseInfo
        let guide = phaseGuide
        let diet = profile.diet
        let headline = guide.headline(forMood: dailyLog.mood)
        let heroFoods = headline.foods(for: diet).map { $0.name.lowercased() }
        let otherFoods = guide.rows(excluding: headline)
            .flatMap { $0.foods(for: diet, limit: 3).map { $0.name.lowercased() } }

        let symptoms = profile.symptoms.isEmpty ? "none" : profile.symptoms.joined(separator: ", ")
        let dietText = diet.isEmpty ? "no restrictions" : diet.joined(separator: ", ")
        let cookingStyles = profile.cookingStyles.isEmpty ? "no preference" : profile.cookingStyles.joined(separator: ", ")
        let cookingStyleNotes = profile.cookingStyleNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        let avoidNames = Array(recentRecipeNames.prefix(20))

        var context = """
        - Phase: \(phase.name), day \(cycleDay) of \(cycleLength). Today's focus: \(headline.headline.lowercased()) (\(headline.nutrient)).
        - Today's hero foods (build each meal around at least one): \(heroFoods.joined(separator: ", "))
        - Other phase foods to draw on: \(otherFoods.joined(separator: ", "))
        - Season: \(currentSeason()), favour what's in season
        - How she feels: \(dailyLog.mood ?? "steady")
        - Symptoms to address: \(symptoms)
        - Dietary preferences (must respect): \(dietText)
        - Cooking style & flavour profile: \(cookingStyles)\(cookingStyleNotes.isEmpty ? "" : ". Additional: \(cookingStyleNotes)")
        - Go easy on: \(guide.goEasy)
        """
        if !avoidNames.isEmpty {
            context += "\n- Don't repeat these recent recipes: \(avoidNames.joined(separator: ", "))"
        }

        let prompt = """
        You are Ona, a warm, knowledgeable nutritionist who designs meals around the menstrual cycle.

        Plan today's meals for one person: exactly 3 recipes, in this order: a breakfast, a lunch, a dinner. Breakfast about 10 minutes, lunch about 15, dinner 30 minutes or less. Make them different from each other.

        Context:
        \(context)

        Quantities are for 1 serving: main components in substantive amounts (e.g. 80 g, ½ cup, 1 fillet), oils and spices in proportionally smaller ones (1 tbsp, ½ tsp).

        Respond with ONLY a valid JSON object: no prose, no markdown, no code fences.

        {
          "recipes": [
            {
              "name": "short evocative name (max 6 words)",
              "time": "e.g. 25 min",
              "why": "ONE warm sentence (max 18 words) tying it to her phase and how she feels",
              "icon": "one of: bowl, salmon, leaf, seed, cup, fruit",
              "ingredients": ["6-9 lines, each 'quantity unit ingredient'"],
              "steps": ["3-5 brief steps, one sentence each"]
            }
          ]
        }
        """

        let text = try await callAnthropic(prompt: prompt)
        let data = try decodeGeneratedRecipes(text)
        let meals: [MealType] = [.breakfast, .lunch, .dinner]
        guard data.count >= 3 else { throw URLError(.cannotParseResponse) }
        recentRecipeNames = Array((data.prefix(3).map(\.name) + recentRecipeNames).prefix(21))
        return zip(meals, data).map { meal, r in
            Recipe(name: r.name,
                   time: "\(meal.rawValue) · \(r.time)",
                   why: r.why,
                   ingredients: r.ingredients,
                   steps: r.steps,
                   icon: validIcon(r.icon),
                   phase: phase.name)
        }
    }

    // MARK: - HealthKit connect flow

    func connectHealthKit() async {
        healthKitLoading = true
        healthKitError = nil
        do {
            try await HealthKitManager.shared.requestAuthorization()
            profile.healthKitConnected = true
            await loadCycleData()
        } catch {
            healthKitError = "Couldn't connect to Apple Health. You can try again from Settings."
        }
        healthKitLoading = false
        advance()
    }

    func loadCycleData() async {
        let (day, length) = await HealthKitManager.shared.fetchCycleData()
        cycleDay = day
        cycleLength = length
    }

    // MARK: - Navigation

    func advance() {
        switch screen {
        case .connect:             screen = .signupSymptoms
        case .signupSymptoms:      screen = .signupDiet
        case .signupDiet:          screen = .signupCookingStyle
        case .signupCookingStyle:  screen = .home
        case .home:                break
        }
    }

    func back() {
        switch screen {
        case .signupDiet:          screen = .signupSymptoms
        case .signupCookingStyle:  screen = .signupDiet
        default:                   break
        }
    }
}

// MARK: - Response parsing

private struct GeneratedRecipesResponse: Decodable {
    let recipes: [GeneratedRecipeData]
}

/// Pulls the JSON object out of a model reply (tolerating code fences or stray prose) and decodes it.
func decodeGeneratedRecipes(_ text: String) throws -> [GeneratedRecipeData] {
    guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end else {
        throw URLError(.cannotParseResponse)
    }
    let json = Data(text[start...end].utf8)
    let decoded = try JSONDecoder().decode(GeneratedRecipesResponse.self, from: json)
    guard !decoded.recipes.isEmpty else { throw URLError(.cannotParseResponse) }
    return decoded.recipes
}
