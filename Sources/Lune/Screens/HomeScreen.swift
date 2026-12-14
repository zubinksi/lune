import SwiftUI

// MARK: - Today
// The phase guide: one headline focus chosen by mood, a few benefit rows of foods,
// and "Create a recipe". Tapping any food opens the generator with it included.
struct HomeScreen: View {
    @EnvironmentObject var appState: AppState

    @State private var showSettings = false
    @State private var showSavedRecipes = false
    @State private var showWhy = false
    @State private var moodOpen = false
    @State private var generator: GeneratorLaunch? = nil
    @State private var titleCollapsed = false

    struct GeneratorLaunch: Identifiable {
        let id = UUID()
        let include: [String]
    }

    private let moods = ["Steady", "Tender", "Tired", "Bloated"]

    private var phase: CyclePhaseInfo { appState.phaseInfo }
    private var guide: PhaseGuide { appState.phaseGuide }
    private var diet: [String] { appState.profile.diet }
    private var headline: NutritionFocus { guide.headline(forMood: appState.dailyLog.mood) }

    private func refreshIfNeeded() {
        guard appState.profile.healthKitConnected else { return }
        Task { await appState.loadCycleData() }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                headlineSection.padding(.top, 22)
                rowsSection.padding(.top, 22)
                createSection.padding(.top, 20)
            }
            .padding(.bottom, 24)
        }
        .coordinateSpace(name: "todayScroll")
        .onPreferenceChange(TitleOffsetKey.self) { y in
            let collapsed = y < -30
            if collapsed != titleCollapsed {
                withAnimation(.easeOut(duration: 0.15)) { titleCollapsed = collapsed }
            }
        }
        .overlay(alignment: .top) {
            if titleCollapsed { compactBar.transition(.opacity) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            tabBar.background(PaperBackground().ignoresSafeArea(edges: .bottom))
        }
        .background(PaperBackground().ignoresSafeArea())
        .onAppear {
            refreshIfNeeded()
            if appState.dailyLog.mood == nil { moodOpen = true }
        }
        .sensoryFeedback(.selection, trigger: appState.dailyLog.mood)
        .sensoryFeedback(.impact(weight: .light), trigger: generator?.id)
        .sheet(isPresented: $showSavedRecipes) {
            SavedRecipesLibrarySheet().environmentObject(appState)
        }
        .sheet(isPresented: $showSettings) {
            SettingsScreen().environmentObject(appState)
        }
        .sheet(isPresented: $showWhy) {
            WhySheet().environmentObject(appState)
        }
        .sheet(item: $generator) { launch in
            RecipeGeneratorSheet(include: launch.include).environmentObject(appState)
        }
    }

    // MARK: - Header (phase band)
    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text("Today")
                    .font(LFont.displayRegular(40))
                    .foregroundColor(.lInk)
                    .accessibilityAddTraits(.isHeader)
                    .background(GeometryReader { g in
                        Color.clear.preference(key: TitleOffsetKey.self,
                                               value: g.frame(in: .named("todayScroll")).minY)
                    })
                Spacer()
                moodChip
            }

            HStack(spacing: 10) {
                MoonIcon(phase: phase.phase, size: 18,
                         litColor: Color.phase(named: phase.name),
                         darkColor: Color.lInk.opacity(0.10))
                Text("\(phase.name) · Day \(appState.cycleDay) of \(appState.cycleLength)")
                    .font(LFont.body(14, weight: .medium))
                    .foregroundColor(.lInk)
                Spacer()
                Button("Why?") { showWhy = true }
                    .font(LFont.body(13))
                    .foregroundColor(.lPlum)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Why these foods")
            }
            .padding(.top, 4)

            FourPhaseStrip(currentDay: appState.cycleDay, cycleLength: appState.cycleLength,
                           fill: Color.phase(named: phase.name), height: 4)
                .accessibilityHidden(true)

            if moodOpen {
                moodPicker
                    .padding(.top, 14)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 18)
        .background(PaperBackground(phase: phase.name).ignoresSafeArea(edges: .top))
    }

    private var moodChip: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { moodOpen.toggle() }
        } label: {
            HStack(spacing: 6) {
                Text(appState.dailyLog.mood ?? "How do you feel?")
                    .font(LFont.body(13))
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .medium))
                    .rotationEffect(.degrees(moodOpen ? 180 : 0))
            }
            .foregroundColor(.lInk)
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .background(Color.lPaper)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.lRuleStrong, lineWidth: 1))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(appState.dailyLog.mood.map { "Mood: \($0). Change" } ?? "Log how you feel")
    }

    private var moodPicker: some View {
        HStack(spacing: 6) {
            ForEach(moods, id: \.self) { m in
                let selected = appState.dailyLog.mood == m
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        appState.dailyLog.mood = m
                        moodOpen = false
                    }
                } label: {
                    Text(m)
                        .font(LFont.body(13))
                        .foregroundColor(selected ? .lOnPlum : .lInk)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(selected ? Color.lPlum : Color.lPaper)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(selected ? Color.lPlum : Color.lRuleStrong, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    // MARK: - Headline focus
    private var becauseLine: String {
        if let mood = appState.dailyLog.mood, mood != "Steady" {
            return "Because you feel \(mood.lowercased())"
        }
        return "\(phase.name) focus"
    }

    private var headlineSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(becauseLine)
                .font(LFont.body(12.5))
                .foregroundColor(.lInk3)
            Text(headline.headline)
                .font(LFont.display(32, italic: true))
                .foregroundColor(.lInk)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
            Text(headline.why)
                .font(LFont.body(14))
                .foregroundColor(.lInk2)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)

            HStack(spacing: 8) {
                ForEach(headline.foods(for: diet), id: \.self) { food in
                    foodTile(food)
                }
            }
            .padding(.top, 14)
        }
        .padding(.horizontal, 24)
        .animation(.easeInOut(duration: 0.2), value: headline.kind)
    }

    private func foodTile(_ food: GuideFood) -> some View {
        Button {
            generator = GeneratorLaunch(include: [food.name])
        } label: {
            VStack(spacing: 8) {
                FoodIconView(kind: food.icon, size: 30, color: .lPlum)
                Text(food.name)
                    .font(LFont.body(13))
                    .foregroundColor(.lInk)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 92)
            .background(Color.lPaper)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.lRule, lineWidth: 1))
        }
        .buttonStyle(ScaleButtonStyle())
        .accessibilityLabel(food.name)
        .accessibilityHint("Create a recipe with \(food.name.lowercased())")
    }

    // MARK: - Benefit rows
    private var rowsSection: some View {
        let rows = guide.rows(excluding: headline)
        return VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.kind) { i, row in
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(row.rowTitle)
                                .font(LFont.body(14.5, weight: .medium))
                                .foregroundColor(.lInk)
                            Text(row.nutrient)
                                .font(LFont.body(12.5))
                                .foregroundColor(.lInk3)
                        }
                        FlowLayout(spacing: 6) {
                            ForEach(row.foods(for: diet), id: \.self) { food in
                                foodChip(food)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 13)
                    .padding(.bottom, 14)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if i < rows.count - 1 {
                        Rectangle().fill(Color.lRule).frame(height: 1)
                    }
                }
            }
            .background(Color.lPaper)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.lRule, lineWidth: 1))

            Text("Go easy on \(guide.goEasy).")
                .font(LFont.body(13))
                .foregroundColor(.lInk3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
                .padding(.horizontal, 4)
        }
        .padding(.horizontal, 24)
        .animation(.easeInOut(duration: 0.2), value: headline.kind)
    }

    private func foodChip(_ food: GuideFood) -> some View {
        Button {
            generator = GeneratorLaunch(include: [food.name])
        } label: {
            Text(food.name.lowercased())
                .font(LFont.body(13.5))
                .foregroundColor(.lInk)
                .padding(.horizontal, 13)
                .frame(minHeight: 34)
                .background(Color.lCream)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.lRuleStrong, lineWidth: 1))
        }
        .buttonStyle(ScaleButtonStyle())
        .accessibilityHint("Create a recipe with \(food.name.lowercased())")
    }

    // MARK: - Create
    private var createSection: some View {
        let saved = appState.savedForCurrentPhase.count
        return VStack(spacing: 2) {
            Button {
                generator = GeneratorLaunch(include: [])
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "sparkle")
                        .font(.system(size: 14, weight: .medium))
                    Text("Create a recipe")
                        .font(LFont.body(15, weight: .medium))
                }
                .foregroundColor(.lOnPlum)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Color.lPlum)
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleButtonStyle())

            HStack {
                Text("Tip: tap any food to start with it")
                    .font(LFont.body(12.5))
                    .foregroundColor(.lInk3)
                Spacer()
                if saved > 0 {
                    Button("\(saved) saved ›") { showSavedRecipes = true }
                        .font(LFont.body(13))
                        .foregroundColor(.lPlum)
                        .frame(minHeight: 44)
                        .accessibilityLabel("\(saved) saved \(phase.name.lowercased()) recipes")
                }
            }
            .frame(minHeight: 44)
        }
        .padding(.horizontal, 24)
    }

    // MARK: - Compact title (shown once the large title scrolls away)
    private var compactBar: some View {
        HStack(spacing: 6) {
            Text("Today")
                .font(LFont.body(15, weight: .medium))
            Text("· \(phase.name) day \(appState.cycleDay)")
                .font(LFont.body(13))
                .foregroundColor(.lInk2)
        }
        .foregroundColor(.lInk)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(.bar, ignoresSafeAreaEdges: .top)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.lRule).frame(height: 0.5)
        }
    }

    // MARK: - Tab bar
    private var tabBar: some View {
        HStack(spacing: 0) {
            tabBarItem(icon: "sun.horizon", label: "Today", active: true) {}
            tabBarItem(icon: "bookmark", label: "Saved", active: false) { showSavedRecipes = true }
            tabBarItem(icon: "person", label: "You", active: false) { showSettings = true }
        }
        .background(Color.lCream.overlay(
            Rectangle().fill(Color.lRule).frame(height: 0.5), alignment: .top))
    }

    private func tabBarItem(icon: String, label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: active ? .regular : .light))
                Text(label)
                    .font(LFont.body(10, weight: active ? .medium : .regular))
            }
            .foregroundColor(active ? .lInk : .lInk3)
            .frame(maxWidth: .infinity)
            .frame(height: 60)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

private struct TitleOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

// MARK: - Tell Ona sheet
struct TellOnaSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack(alignment: .top) {
            PaperBackground().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer().frame(height: 80)
                    CraveSearchSection(embedded: true)
                }
                .padding(.horizontal, 24)
            }
            HStack {
                Text("Ask Ona")
                    .font(LFont.display(22))
                    .foregroundColor(.lInk)
                Spacer()
                Button { dismiss() } label: {
                    Text("Done")
                        .font(LFont.body(15, weight: .medium))
                        .foregroundColor(.lPlum)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.lCream)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.lRule, lineWidth: 1))
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .background(Color.lCream)
        }
        .presentationBackground(Color.lCream)
    }
}

// MARK: - Mood option button
struct MoodOptionButton: View {
    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(LFont.body(13))
                .tracking(0.1)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(selected ? Color.lPlum : Color.lPaper)
                .foregroundColor(selected ? .lCream : .lInk)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? Color.lPlum : Color.lRule, lineWidth: 1))
        }
        .animation(.easeInOut(duration: 0.18), value: selected)
    }
}

// MARK: - Recipe card
struct RecipeCard: View {
    let recipe: Recipe
    let currentPhase: String
    @EnvironmentObject var appState: AppState

    var isSaved: Bool {
        appState.savedRecipes.contains { $0.name == recipe.name }
    }

    var iconColor: Color {
        switch recipe.icon {
        case "salmon": return .lTerracottaDeep
        case "leaf":   return .lSage
        default:       return .lTerracotta
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.lCream)
                    .frame(width: 64, height: 64)
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lRule, lineWidth: 1))
                FoodIconView(kind: recipe.icon, size: 42, color: iconColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(recipe.time.uppercased())
                Text(recipe.name)
                    .font(LFont.displayRegular(19))
                    .foregroundColor(.lInk)
                    .lineSpacing(2)
                BodyText(text: recipe.why, size: 12.5)
                    .lineSpacing(2)
            }

            Spacer(minLength: 0)

            Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(isSaved ? .lPlum : .lInk)
                .padding(.top, 4)
                .onTapGesture {
                    if isSaved {
                        appState.savedRecipes.removeAll { $0.name == recipe.name }
                    } else {
                        var r = recipe
                        r.phase = currentPhase
                        appState.savedRecipes.append(r)
                    }
                }
                .animation(.easeInOut(duration: 0.15), value: isSaved)
        }
        .padding(18)
        .cardStyle()
    }
}

// MARK: - Nourishment card (tappable row → RecipeDetailView)
struct NourishmentCard: View {
    let recipe: Recipe
    let currentPhase: String
    @EnvironmentObject var appState: AppState
    @State private var showDetail = false

    var isSaved: Bool {
        appState.savedRecipes.contains { $0.name == recipe.name }
    }

    var iconColor: Color {
        switch recipe.icon {
        case "salmon": return .lTerracottaDeep
        case "leaf":   return .lSage
        default:       return .lTerracotta
        }
    }

    var body: some View {
        Button { showDetail = true } label: {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.lCream)
                        .frame(width: 52, height: 52)
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.lRule, lineWidth: 1))
                    FoodIconView(kind: recipe.icon, size: 34, color: iconColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Eyebrow(recipe.time)
                    Text(recipe.name)
                        .font(LFont.displayRegular(17))
                        .foregroundColor(.lInk)
                        .lineSpacing(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                HStack(spacing: 12) {
                    Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(isSaved ? .lPlum : .lInk3)
                        .animation(.easeInOut(duration: 0.15), value: isSaved)
                        .onTapGesture {
                            if isSaved {
                                appState.savedRecipes.removeAll { $0.name == recipe.name }
                            } else {
                                var r = recipe
                                r.phase = currentPhase
                                appState.savedRecipes.append(r)
                            }
                        }

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.lInk3)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
        .buttonStyle(.plain)
        .fullScreenCover(isPresented: $showDetail) {
            RecipeDetailView(recipe: recipe, currentPhase: currentPhase)
                .environmentObject(appState)
        }
    }
}

// MARK: - Saved recipe detail sheet
struct SavedRecipeSheet: View {
    let recipe: Recipe
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var showShareSheet = false
    @State private var shareImage: UIImage? = nil

    var body: some View {
        ZStack(alignment: .top) {
            PaperBackground().ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer().frame(height: 80)

                    Eyebrow(recipe.time.uppercased())
                    Spacer().frame(height: 8)
                    Text(recipe.name)
                        .font(LFont.display(28))
                        .foregroundColor(.lInk)
                        .lineSpacing(3)
                    Spacer().frame(height: 8)
                    BodyText(text: recipe.why, size: 14)
                    Spacer().frame(height: 28)

                    if !recipe.ingredients.isEmpty {
                        Eyebrow("Ingredients")
                        Spacer().frame(height: 12)
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(recipe.ingredients, id: \.self) { item in
                                HStack(alignment: .top, spacing: 10) {
                                    Circle()
                                        .fill(Color.lTerracotta)
                                        .frame(width: 4, height: 4)
                                        .padding(.top, 7)
                                    Text(item)
                                        .font(LFont.body(14))
                                        .foregroundColor(.lInk2)
                                        .lineSpacing(2)
                                }
                            }
                        }
                        Spacer().frame(height: 28)
                    }

                    if !recipe.steps.isEmpty {
                        Eyebrow("Prep")
                        Spacer().frame(height: 12)
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(recipe.steps.indices, id: \.self) { i in
                                HStack(alignment: .top, spacing: 12) {
                                    Text(String(format: "%02d", i + 1))
                                        .font(LFont.mono(10))
                                        .tracking(1)
                                        .foregroundColor(.lInk3)
                                        .padding(.top, 3)
                                    Text(recipe.steps[i])
                                        .font(LFont.body(14))
                                        .foregroundColor(.lInk2)
                                        .lineSpacing(2)
                                }
                            }
                        }
                        Spacer().frame(height: 28)
                    }

                    Button {
                        let card = RecipeShareCard(recipe: recipe, phase: recipe.phase.isEmpty ? "Saved" : recipe.phase)
                            .environment(\.colorScheme, .light)
                        let renderer = ImageRenderer(content: card)
                        renderer.scale = 3.0
                        if let image = renderer.uiImage {
                            shareImage = image
                            showShareSheet = true
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 13, weight: .regular))
                            Text("Share recipe")
                                .font(LFont.body(13))
                        }
                        .foregroundColor(.lInk2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Color.lPaper)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.lRule, lineWidth: 1))
                    }
                    .sheet(isPresented: $showShareSheet) {
                        if let img = shareImage {
                            ShareSheet(items: [img]).ignoresSafeArea()
                        }
                    }

                    Spacer().frame(height: 10)

                    Button {
                        appState.savedRecipes.removeAll { $0.name == recipe.name }
                        dismiss()
                    } label: {
                        Text("Remove bookmark")
                            .font(LFont.body(13))
                            .foregroundColor(.lRed.opacity(0.7))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Color.lPaper)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.lRed.opacity(0.2), lineWidth: 1))
                    }

                    Spacer().frame(height: 40)
                }
                .padding(.horizontal, 24)
            }

            HStack {
                Text(recipe.phase.isEmpty ? "Saved recipe" : recipe.phase)
                    .font(LFont.display(20))
                    .foregroundColor(.lInk)
                Spacer()
                Button { dismiss() } label: {
                    Text("Done")
                        .font(LFont.body(15, weight: .medium))
                        .foregroundColor(.lPlum)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.lCream)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.lRule, lineWidth: 1))
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .background(Color.lCream)
        }
        .presentationBackground(Color.lCream)
    }
}

// MARK: - Saved recipes library sheet
struct SavedRecipesLibrarySheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedRecipe: Recipe? = nil

    private let phaseOrder = ["Menstrual", "Follicular", "Ovulatory", "Luteal"]

    private var groupedRecipes: [(phase: String, recipes: [Recipe])] {
        phaseOrder.compactMap { phase in
            let recipes = appState.savedRecipes.filter { $0.phase == phase }
            return recipes.isEmpty ? nil : (phase: phase, recipes: recipes)
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            PaperBackground().ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer().frame(height: 80)

                    if appState.savedRecipes.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("No saved recipes yet.")
                                .font(LFont.display(22))
                                .foregroundColor(.lInk)
                            BodyText(text: "Bookmark recipes you create and they'll appear here, grouped by phase.", size: 14)
                        }
                        .padding(.top, 40)
                    } else {
                        ForEach(groupedRecipes, id: \.phase) { group in
                            Eyebrow(group.phase)
                            Spacer().frame(height: 12)

                            VStack(spacing: 0) {
                                ForEach(group.recipes) { recipe in
                                    Button { selectedRecipe = recipe } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(recipe.name)
                                                    .font(LFont.displayRegular(17))
                                                    .foregroundColor(.lInk)
                                                    .multilineTextAlignment(.leading)
                                                Text(recipe.time)
                                                    .font(LFont.body(12))
                                                    .foregroundColor(.lInk3)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 11))
                                                .foregroundColor(.lInk3)
                                        }
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 14)
                                    }
                                    .buttonStyle(.plain)

                                    if recipe.id != group.recipes.last?.id {
                                        Divider()
                                            .background(Color.lRule)
                                            .padding(.leading, 16)
                                    }
                                }
                            }
                            .background(Color.lPaper)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.lRule, lineWidth: 1))

                            Spacer().frame(height: 28)
                        }
                    }

                    Spacer().frame(height: 40)
                }
                .padding(.horizontal, 24)
            }

            HStack {
                Text("Saved")
                    .font(LFont.display(22))
                    .foregroundColor(.lInk)
                Spacer()
                Button { dismiss() } label: {
                    Text("Done")
                        .font(LFont.body(15, weight: .medium))
                        .foregroundColor(.lPlum)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.lCream)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.lRule, lineWidth: 1))
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .background(Color.lCream)
        }
        .sheet(item: $selectedRecipe) { recipe in
            SavedRecipeSheet(recipe: recipe)
                .environmentObject(appState)
        }
        .presentationBackground(Color.lCream)
    }
}

// MARK: - Recipe share text
func recipeShareText(_ recipe: Recipe) -> String {
    var lines: [String] = []
    lines.append(recipe.name)
    if !recipe.time.isEmpty { lines.append(recipe.time) }
    if !recipe.why.isEmpty { lines.append("\n\(recipe.why)") }
    if !recipe.ingredients.isEmpty {
        lines.append("\nIngredients:")
        lines.append(contentsOf: recipe.ingredients.map { "• \($0)" })
    }
    if !recipe.steps.isEmpty {
        lines.append("\nSteps:")
        lines.append(contentsOf: recipe.steps.enumerated().map { "\($0.offset + 1). \($0.element)" })
    }
    lines.append("\n— Shared from Ona")
    return lines.joined(separator: "\n")
}

// MARK: - Four-phase progress strip (proportional, full-width)
struct FourPhaseStrip: View {
    let currentDay: Int
    let cycleLength: Int
    var fill: Color = .lPlum
    var height: CGFloat = 6

    private struct Segment {
        let start: Int
        let end: Int
        var days: Int { end - start + 1 }
    }

    private var segments: [Segment] {
        [
            Segment(start: 1,  end: 5),
            Segment(start: 6,  end: 13),
            Segment(start: 14, end: 16),
            Segment(start: 17, end: max(17, cycleLength)),
        ]
    }

    private func isActive(_ s: Segment) -> Bool {
        currentDay >= s.start && currentDay <= s.end
    }

    private func progress(_ s: Segment) -> Double {
        guard isActive(s) else { return 0 }
        let span = Double(s.days)
        guard span > 0 else { return 1 }
        return Double(currentDay - s.start + 1) / span
    }

    var body: some View {
        let spacing: CGFloat = 4
        let totalSpacing = spacing * CGFloat(segments.count - 1)
        let totalDays = Double(max(1, cycleLength))

        GeometryReader { geo in
            let availableWidth = geo.size.width - totalSpacing
            HStack(spacing: spacing) {
                ForEach(segments.indices, id: \.self) { i in
                    let s = segments[i]
                    let segWidth = CGFloat(Double(s.days) / totalDays) * availableWidth
                    let active = isActive(s)
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.lInk.opacity(0.12))
                        if active {
                            Capsule()
                                .fill(fill)
                                .frame(width: max(6, segWidth * CGFloat(progress(s))))
                        }
                    }
                    .frame(width: segWidth, height: height)
                    .animation(.easeInOut(duration: 0.4), value: active)
                }
            }
        }
        .frame(height: height)
    }
}

// MARK: - Cycle strip
struct CycleStripView: View {
    let day: Int
    let length: Int

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(1...length, id: \.self) { d in
                        let info = cyclePhase(day: d, length: length)
                        let isToday = d == day
                        VStack(spacing: 6) {
                            MoonIcon(
                                phase: info.phase,
                                size: isToday ? 14 : 10,
                                litColor: .lInk,
                                darkColor: Color(red: 42/255, green: 37/255, blue: 32/255).opacity(0.12)
                            )
                            if isToday {
                                Circle()
                                    .fill(Color.lTerracotta)
                                    .frame(width: 4, height: 4)
                            } else {
                                Color.clear.frame(width: 4, height: 4)
                            }
                        }
                        .id(d)
                    }
                }
                .padding(.vertical, 4)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity)
            .onAppear {
                proxy.scrollTo(day, anchor: .center)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
