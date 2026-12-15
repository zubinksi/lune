import SwiftUI

// MARK: - Today
// The phase guide. A header, a step lighter than the page, with the day, the phase and a cycle gauge;
// the mood check-in; a headline focus chosen by mood; three focus foods as tiles on the phase's
// band paper; then today's breakfast, lunch and dinner built around them, made ahead so they're
// there on open. Tapping a tile picks it; "Make something else" (or "with N") opens the
// generator, where the phase's benefits live as food pills, with the picks. No tab bar: profile sits top right, saved recipes beside the main button.
struct HomeScreen: View {
    @EnvironmentObject var appState: AppState

    @State private var showSettings = false
    @State private var showSavedRecipes = false
    @State private var showGrocery = false
    @State private var showWhy = false
    @State private var openRecipe: Recipe? = nil
    @Environment(\.scenePhase) private var scenePhase
    @State private var picks: [String] = []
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
    private var heroFoods: [GuideFood] { headline.foods(for: diet) }

    /// Today's breakfast, lunch and dinner for the current focus, once made.
    private var meals: [Recipe]? { appState.todayMeals[appState.todayMealsKey] }

    private func refreshIfNeeded() {
        guard appState.profile.healthKitConnected else { return }
        Task { await appState.loadCycleData() }
    }

    private func isPicked(_ name: String) -> Bool { picks.contains(name) }

    private func togglePick(_ name: String) {
        withAnimation(.easeInOut(duration: 0.15)) {
            if isPicked(name) { picks.removeAll { $0 == name } } else { picks.append(name) }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                headlineSection.padding(.top, 24)
                mealsSection.padding(.top, 24)
            }
            .padding(.bottom, 16)
        }
        // Today fits on one screen: it stays put, and only scrolls where it doesn't fit (small phones, large text).
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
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
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .background(alignment: .top) {
            // The header's lifted paper carries on up behind the status bar.
            PaperBackground().overlay(Color.lHeaderLift)
                .frame(height: 0)
                .ignoresSafeArea(edges: .top)
        }
        .background(PaperBackground().ignoresSafeArea())
        .onAppear {
            refreshIfNeeded()
        }
        // Make today's meals for this focus: on open, when the mood changes the focus,
        // and when the app comes back to the front (possibly on a new day).
        .task(id: appState.todayMealsKey) { await appState.loadTodayMeals() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await appState.loadTodayMeals() } }
        }
        .fullScreenCover(item: $openRecipe) { recipe in
            RecipeDetailView(recipe: recipe, currentPhase: phase.name)
                .environmentObject(appState)
        }
        .sensoryFeedback(.selection, trigger: appState.dailyLog.mood)
        .sensoryFeedback(.selection, trigger: picks)
        .sensoryFeedback(.impact(weight: .light), trigger: generator?.id)
        .sheet(isPresented: $showSavedRecipes) {
            SavedRecipesLibrarySheet().environmentObject(appState)
        }
        .sheet(isPresented: $showSettings) {
            SettingsScreen().environmentObject(appState)
        }
        .sheet(isPresented: $showGrocery) {
            GroceryListSheet().environmentObject(appState)
        }
        .sheet(isPresented: $showWhy) {
            WhySheet().environmentObject(appState)
        }
        .sheet(item: $generator) { launch in
            RecipeGeneratorSheet(include: launch.include).environmentObject(appState)
        }
    }

    // MARK: - Header
    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                // Context, not the message: the headline below is the largest type on the page.
                Text("Day \(appState.cycleDay)")
                    .font(LFont.displayRegular(22))
                    .foregroundColor(.lInk)
                    .accessibilityAddTraits(.isHeader)
                    .background(GeometryReader { g in
                        Color.clear.preference(key: TitleOffsetKey.self,
                                               value: g.frame(in: .named("todayScroll")).minY)
                    })
                Spacer()
                // Rarely needed, so quiet: a plain icon, no circle.
                Button { showSettings = true } label: {
                    Image(systemName: "person")
                        .font(.system(size: 18, weight: .light))
                        .foregroundColor(.lInk3)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -12)
                .accessibilityLabel("Profile and settings")
            }

            // The phase name is the way into the Why sheet; a small chevron is the only hint.
            Button { showWhy = true } label: {
                HStack(spacing: 8) {
                    MoonIcon(phase: phase.phase, size: 18,
                             litColor: Color.phase(named: phase.name),
                             darkColor: Color.lInk.opacity(0.10))
                    Text(phase.name)
                        .font(LFont.body(14, weight: .medium))
                        .foregroundColor(.lInk)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.lInk3)
                }
                .frame(minHeight: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(phase.name) phase, day \(appState.cycleDay) of \(appState.cycleLength)")
            .accessibilityHint("What this phase means")

            CycleGauge(day: appState.cycleDay, length: appState.cycleLength)
                .padding(.top, 8)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .background(PaperBackground().overlay(Color.lHeaderLift).ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { EdgeRule() }
    }

    // MARK: - Feeling row and headline focus
    private var headlineSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            feelingRow
                .padding(.bottom, 8)

            Text(headline.headline)
                .font(LFont.display(36, italic: true))
                .foregroundColor(.lInk)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .accessibilityAddTraits(.isHeader)

            Text(headline.why)
                .font(LFont.body(14))
                .foregroundColor(.lInk2)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)

            HStack(spacing: 8) {
                ForEach(heroFoods, id: \.self) { food in
                    foodTile(food)
                }
            }
            .padding(.top, 16)
        }
        .padding(.horizontal, 24)
        .animation(.easeInOut(duration: 0.2), value: headline.kind)
    }

    /// Today's mood; steady until changed. The daily log clears each day.
    private var mood: String { appState.dailyLog.mood ?? "Steady" }

    // The daily check-in. All four moods stay on one line and never collapse; the current
    // one is medium ink with a dotted underline, the others secondary text. Until she answers,
    // the line asks "How are you feeling?" with steady preselected (the page below is already
    // steady's); after her first tap it reads "Feeling", so the answer registers without
    // anything moving. If 14pt doesn't fit (smaller phones), the line drops to 13pt.
    private var feelingRow: some View {
        // Room between the words so the pen loop clears its neighbors; tighter steps
        // for the longer "How are you feeling?" and smaller phones, always on one line.
        ViewThatFits(in: .horizontal) {
            feelingLine(size: 14, gap: 8)
            feelingLine(size: 13, gap: 8)
            feelingLine(size: 13, gap: 6)
            feelingLine(size: 13, gap: 4)
        }
        .frame(height: 24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func feelingLine(size: CGFloat, gap: CGFloat) -> some View {
        let asked = appState.dailyLog.mood == nil
        return HStack(spacing: 0) {
            Text(asked ? "How are you feeling?" : "Feeling")
                .font(LFont.body(size))
                .foregroundColor(.lInk2)
                .padding(.trailing, 4)
                .fixedSize()

            ForEach(moods, id: \.self) { m in
                let current = m == mood
                Button { setMood(m) } label: {
                    Text(m.lowercased())
                        .font(LFont.body(size, weight: current ? .medium : .regular))
                        .foregroundColor(current ? .lInk : .lInk3)
                        // A pen loop around the word, drawn outside its frame so the row keeps its width.
                        .overlay {
                            if current {
                                PenCircle()
                                    .padding(.horizontal, -6)
                                    .padding(.vertical, -5)
                            }
                        }
                        .fixedSize()
                        .padding(.horizontal, gap)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Feeling \(m.lowercased())")
                .accessibilityAddTraits(current && !asked ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(asked ? "How are you feeling today?" : "Feeling")
    }

    private func setMood(_ m: String) {
        let before = headline.kind
        withAnimation(.easeOut(duration: 0.2)) {
            appState.dailyLog.mood = m
            if headline.kind != before { picks = [] }   // a new headline, new foods
        }
    }

    // MARK: - Focus tiles
    // The illustration is the hero: large, anchored bottom-right and bleeding off the
    // tile's edges, on a wash of the phase's band paper so the warm print reads against it.
    private func foodTile(_ food: GuideFood) -> some View {
        let on = isPicked(food.name)
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return Button { togglePick(food.name) } label: {
            Text(food.name)
                .font(LFont.body(14, weight: .medium))
                .foregroundColor(on ? .lOnPlum : .lInk)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 11)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
                .background(alignment: .bottomTrailing) {
                    FoodImage(name: food.name, fallbackKind: food.icon, size: 104)
                        .shadow(color: Color(hex: "231F1B").opacity(on ? 0.35 : 0.22), radius: 5, x: 0, y: 5)
                        .offset(x: 18, y: 20)
                }
                .background {
                    if on {
                        Color.lPlum
                    } else {
                        PaperBackground(phase: phase.name)
                    }
                }
                .clipShape(shape)
                .overlay {
                    if on {
                        shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 2)
                            .overlay(shape.strokeBorder(Color.lPlumEdge, lineWidth: 1))
                    } else {
                        shape.strokeBorder(Color.lHighlight, lineWidth: 2)
                            .overlay(shape.strokeBorder(Color.phase(named: phase.name).opacity(0.16), lineWidth: 1))
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    Image(systemName: on ? "checkmark" : "plus")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(on ? .lPlum : .lOnPlum)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(on ? Color.lOnPlum : Color.lPlum))
                        .padding(9)
                }
            .contentShape(shape)
        }
        .buttonStyle(ScaleButtonStyle())
        .accessibilityLabel(food.name)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityHint(on ? "Remove from your recipe" : "Add to your recipe")
    }

    // MARK: - Today's recipes
    // Breakfast, lunch and dinner built around the hero foods, in one card. No images:
    // the tiles above carry the illustrations. Tap a row for the recipe; the bookmark saves it.
    @ViewBuilder
    private var mealsSection: some View {
        if appState.aiEnabled {
            VStack(alignment: .leading, spacing: 8) {
                Text("Today's recipes")
                    .font(LFont.body(15, weight: .medium))
                    .foregroundColor(.lInk)
                    .accessibilityAddTraits(.isHeader)

                Group {
                    if let meals {
                        VStack(spacing: 0) {
                            ForEach(Array(meals.enumerated()), id: \.element.id) { i, recipe in
                                if i > 0 { EdgeRule() }
                                mealRow(recipe)
                            }
                        }
                        .transition(.opacity)
                    } else if appState.todayMealsFailed.contains(appState.todayMealsKey) {
                        mealsFailed
                    } else {
                        mealsLoading
                    }
                }
                .surface(radius: 18)
            }
            .padding(.horizontal, 24)
            .animation(.easeInOut(duration: 0.25), value: meals?.map(\.id))
        }
    }

    /// "Breakfast · 10 min" → ("Breakfast", "10 min").
    private func mealParts(_ recipe: Recipe) -> (meal: String, time: String) {
        let parts = recipe.time.components(separatedBy: " · ")
        return parts.count == 2 ? (parts[0], parts[1]) : ("", recipe.time)
    }

    private func isSaved(_ recipe: Recipe) -> Bool {
        appState.savedRecipes.contains { $0.name == recipe.name }
    }

    private func toggleSave(_ recipe: Recipe) {
        if isSaved(recipe) {
            appState.savedRecipes.removeAll { $0.name == recipe.name }
        } else {
            appState.savedRecipes.append(recipe)
        }
    }

    private func mealRow(_ recipe: Recipe) -> some View {
        let (meal, time) = mealParts(recipe)
        let saved = isSaved(recipe)
        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 10) {
                    Text(meal.uppercased())
                        .foregroundColor(.lInk2)
                    Text(time.uppercased())
                        .foregroundColor(.lInk3)
                }
                .font(LFont.mono(11))
                .tracking(0.6)
                Text(recipe.name)
                    .font(LFont.displayRegular(17))
                    .foregroundColor(.lInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button { toggleSave(recipe) } label: {
                Image(systemName: saved ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundColor(saved ? .lPlum : .lInk3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, -10)
            .accessibilityLabel(saved ? "Remove \(recipe.name) from saved" : "Save \(recipe.name)")
            .sensoryFeedback(.success, trigger: saved)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture { openRecipe = recipe }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(meal), \(recipe.name), \(time)")
        .accessibilityAction(named: "View recipe") { openRecipe = recipe }
    }

    /// Placeholder rows while Ona plans the day: the meal names are known, the recipes aren't.
    private var mealsLoading: some View {
        VStack(spacing: 0) {
            ForEach(Array(["Breakfast", "Lunch", "Dinner"].enumerated()), id: \.offset) { i, meal in
                if i > 0 { EdgeRule() }
                VStack(alignment: .leading, spacing: 8) {
                    Text(meal.uppercased())
                        .font(LFont.mono(11))
                        .tracking(0.6)
                        .foregroundColor(.lInk3)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color.lInk.opacity(0.07))
                        .frame(width: ([190, 230, 170] as [CGFloat])[i], height: 16)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
        }
        .phaseAnimator([0.55, 1.0]) { content, o in content.opacity(o) } animation: { _ in .easeInOut(duration: 0.9) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ona is planning today's recipes")
    }

    private var mealsFailed: some View {
        HStack(spacing: 12) {
            Text("Ona couldn't plan today's recipes just now.")
                .font(LFont.body(14))
                .foregroundColor(.lInk2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Try again") {
                Task { await appState.loadTodayMeals(retry: true) }
            }
            .font(LFont.body(14, weight: .medium))
            .foregroundColor(.lPlum)
            .frame(minHeight: 44)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: - Bottom bar: the main action, and saved recipes beside it
    private var bottomBar: some View {
        let saved = appState.savedRecipes.count
        return HStack(spacing: 10) {
            Button {
                generator = GeneratorLaunch(include: picks)
            } label: {
                Text(picks.isEmpty ? "Make something else" : "Make something with \(picks.count)")
                    .font(LFont.body(15, weight: .medium))
                    .foregroundColor(.lOnPlum)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .raisedPlum(Capsule())
                    .contentTransition(.numericText())
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel(picks.isEmpty ? "Make something else"
                                : "Make something with \(picks.joined(separator: ", ").lowercased())")

            Button { showSavedRecipes = true } label: {
                Image(systemName: "bookmark")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundColor(.lInk)
                    .frame(width: 54, height: 54)
                    .raised(Circle())
                    .overlay(alignment: .topTrailing) {
                        if saved > 0 {
                            Text("\(saved)")
                                .font(LFont.mono(10, weight: .medium))
                                .foregroundColor(.lCream)
                                .padding(.horizontal, 5)
                                .frame(minWidth: 18, minHeight: 18)
                                .background(Capsule().fill(Color.lInk))
                                .offset(x: 3, y: -3)
                        }
                    }
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel(saved == 0 ? "Saved recipes" : "Saved recipes, \(saved)")

            Button { showGrocery = true } label: {
                Image(systemName: "cart")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundColor(.lInk)
                    .frame(width: 54, height: 54)
                    .raised(Circle())
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel("Grocery list")
        }
        .padding(.horizontal, 24)
        .padding(.top, 16)
        .padding(.bottom, 8)
        .background {
            // Paper that fades in over the content scrolling beneath it.
            PaperBackground()
                .ignoresSafeArea(edges: .bottom)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0),
                                             .init(color: .black, location: 0.22)],
                                     startPoint: .top, endPoint: .bottom))
        }
    }

    // MARK: - Compact title (shown once the large title scrolls away)
    private var compactBar: some View {
        HStack(spacing: 6) {
            Text("Day \(appState.cycleDay)")
                .font(LFont.body(15, weight: .medium))
            Text("· \(phase.name)")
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
}

private struct TitleOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

// MARK: - Cycle gauge
/// One tick per day of the cycle. Today is in its phase color, past days are a tint of
/// theirs, the days ahead are gray. Phase names sit underneath in mono, each as wide as its phase.
/// `decorative` lights every day, for the welcome screen.
/// A straight line along the bottom of its frame, stroked with dashes for a dotted rule.
/// A quick pen loop around the chosen feeling: a slightly tilted oval whose end overshoots
/// its start, as a hand would draw it. Draws itself on when it appears.
private struct PenCircle: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0

    var body: some View {
        PenLoop()
            .trim(from: 0, to: drawn)
            .stroke(Color.lInk2, style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                if reduceMotion { drawn = 1 }
                else { withAnimation(.easeOut(duration: 0.4)) { drawn = 1 } }
            }
    }
}

private struct PenLoop: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let rx = rect.width / 2, ry = rect.height / 2
        let tilt: CGFloat = -0.05                 // a touch off level
        let start: CGFloat = -2.5                 // begins up and to the left
        let sweep: CGFloat = .pi * 2 * 1.1        // goes a little past where it started
        let steps = 80
        var p = Path()
        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let a = start + sweep * t
            // Starts a little wide and finishes a little tight, so the ends cross rather than meet.
            let scale = 1.04 - 0.09 * t + 0.015 * sin(3 * a)
            let x = rx * scale * cos(a), y = ry * scale * sin(a)
            let pt = CGPoint(x: c.x + x * cos(tilt) - y * sin(tilt),
                             y: c.y + x * sin(tilt) + y * cos(tilt))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }
}

struct CycleGauge: View {
    let day: Int
    let length: Int
    var decorative: Bool = false
    var showLabels: Bool = true

    private struct Segment: Identifiable {
        let label: String
        let phase: String
        let days: Int
        var id: String { label }
    }

    private var segments: [Segment] {
        [Segment(label: "Period", phase: "Menstrual", days: 5),
         Segment(label: "Follicular", phase: "Follicular", days: 8),
         Segment(label: "Ovul", phase: "Ovulatory", days: 3),
         Segment(label: "Luteal", phase: "Luteal", days: max(1, length - 16))]
    }

    // Days are 2 pt apart; each phase starts after a wider 6 pt gap, so the change from
    // one phase to the next reads even where two phase colors are close.
    private let dayGap: CGFloat = 2
    private let phaseGap: CGFloat = 6

    /// The first day of each segment, counting from 1.
    private func start(of index: Int) -> Int {
        segments.prefix(index).reduce(1) { $0 + $1.days }
    }

    /// Width of one day's tick for a gauge `width` wide.
    private func tickWidth(_ width: CGFloat) -> CGFloat {
        let count = CGFloat(segments.count)
        let total = CGFloat(segments.reduce(0) { $0 + $1.days })
        let gaps = dayGap * (total - count) + phaseGap * (count - 1)
        return max(1, (width - gaps) / total)
    }

    private func segmentWidth(_ seg: Segment, tick: CGFloat) -> CGFloat {
        tick * CGFloat(seg.days) + dayGap * CGFloat(seg.days - 1)
    }

    var body: some View {
        GeometryReader { g in
            let tick = tickWidth(g.size.width)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: phaseGap) {
                    ForEach(Array(segments.enumerated()), id: \.element.id) { i, seg in
                        HStack(spacing: dayGap) {
                            ForEach(start(of: i)..<(start(of: i) + seg.days), id: \.self) { d in
                                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                    .fill(color(for: d))
                                    .frame(width: tick, height: 8)
                            }
                        }
                    }
                }
                if showLabels {
                    HStack(spacing: phaseGap) {
                        ForEach(segments) { seg in
                            let current = !decorative && cyclePhase(day: day, length: length).name == seg.phase
                            Text(seg.label.uppercased())
                                .font(LFont.mono(11))
                                .tracking(0.4)
                                .minimumScaleFactor(0.8)
                                .foregroundColor(current ? Color.phase(named: seg.phase) : .lInk3)
                                .lineLimit(1)
                                .frame(width: segmentWidth(seg, tick: tick), alignment: .leading)
                        }
                    }
                    .frame(height: 14)
                }
            }
        }
        .frame(height: showLabels ? 28 : 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(decorative ? "" : "Day \(day) of a \(length)-day cycle")
        .accessibilityHidden(decorative)
    }

    private func color(for d: Int) -> Color {
        let c = Color.phase(named: cyclePhase(day: d, length: length).name)
        if decorative { return c.opacity(0.75) }
        if d == day { return c }
        if d < day { return c.opacity(0.32) }
        return Color.lInk.opacity(0.10)
    }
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
                        .raised(Capsule())
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .background(PaperBackground().ignoresSafeArea(edges: .top))
        }
        .presentationBackground { PaperBackground() }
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


    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            RecipeFoodTile(recipe: recipe, phase: recipe.phase, size: 64, radius: 14)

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


    var body: some View {
        Button { showDetail = true } label: {
            HStack(alignment: .center, spacing: 14) {
                RecipeFoodTile(recipe: recipe, phase: recipe.phase, size: 52, radius: 12)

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
                        .raised(Capsule())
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
                        .raised(Capsule())
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .background(PaperBackground().ignoresSafeArea(edges: .top))
        }
        .presentationBackground { PaperBackground() }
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
                            .surface(radius: 16)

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
                        .raised(Capsule())
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .background(PaperBackground().ignoresSafeArea(edges: .top))
        }
        .sheet(item: $selectedRecipe) { recipe in
            SavedRecipeSheet(recipe: recipe)
                .environmentObject(appState)
        }
        .presentationBackground { PaperBackground() }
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
