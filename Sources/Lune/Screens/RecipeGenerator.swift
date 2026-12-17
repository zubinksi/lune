import SwiftUI

// MARK: - Find a recipe
// Opened from Today's "Find a recipe", always at full height. Pick foods from the phase's benefits (today's
// focus first, then cravings, bloating and so on), a meal, what's in the kitchen and a note,
// and Ona builds three ideas around them. Tiles picked on Today arrive already selected.
struct RecipeGeneratorSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var meal: MealType = .forCurrentTime()
    @State private var include: [String]
    @State private var draft = ""
    @State private var notes = ""
    @State private var servings = 1
    @State private var showResults = false
    @FocusState private var focused: Field?

    private enum Field { case kitchen, notes }

    init(include: [String] = []) {
        _include = State(initialValue: include)
    }

    private var phase: CyclePhaseInfo { appState.phaseInfo }
    private var guide: PhaseGuide { appState.phaseGuide }
    private var diet: [String] { appState.profile.diet }

    private struct BenefitRow: Identifiable {
        let focus: NutritionFocus
        let foods: [GuideFood]
        var id: FocusKind { focus.kind }
    }

    /// Today's focus first, then two of the phase's other benefits, each with up to five foods
    /// not already shown in an earlier row.
    private var rows: [BenefitRow] {
        let headline = guide.headline(forMood: appState.dailyLog.mood)
        var seen = Set<String>()
        var out: [BenefitRow] = []
        for row in [headline] + guide.rows(excluding: headline, limit: 2) {
            let all = row.foods(for: diet, limit: 8)
            var fresh = all.filter { !seen.contains($0.name) }
            if fresh.isEmpty { fresh = all }
            let shown = Array(fresh.prefix(5))
            shown.forEach { seen.insert($0.name) }
            out.append(BenefitRow(focus: row, foods: shown))
        }
        return out
    }

    private func isPicked(_ name: String) -> Bool { include.contains(name) }

    private func togglePick(_ name: String) {
        withAnimation(.easeInOut(duration: 0.15)) {
            if isPicked(name) { include.removeAll { $0 == name } } else { include.append(name) }
        }
    }

    private var request: RecipeRequest {
        RecipeRequest(meal: meal, include: include, onHand: appState.kitchen,
                      notes: notes, servings: servings)
    }

    var body: some View {
        NavigationStack {
            form
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $showResults) {
                    GeneratedIdeasView(request: request, onDone: { dismiss() })
                        .environmentObject(appState)
                        .toolbar(.hidden, for: .navigationBar)
                }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground { PaperBackground() }
    }

    // MARK: Form
    // Context, then the meal, then Build it around as the main event: each benefit as a row of
    // food tiles that scrolls sideways. Kitchen, notes and servings sit below in a quieter card.
    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                Text(contextLine)
                    .font(LFont.body(13))
                    .foregroundColor(.lInk3)
                    .padding(.top, 2)

                mealPicker.padding(.top, 20)

                Text("Build it around")
                    .font(LFont.display(26, italic: true))
                    .foregroundColor(.lInk)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 24)
                buildItAround

                label("Fine-tune").padding(.top, 26)
                fineTune.padding(.top, 8)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) { createBar }
        .background(PaperBackground().ignoresSafeArea())
    }

    private var header: some View {
        HStack {
            Text("Find a recipe")
                .font(LFont.displayRegular(28))
                .foregroundColor(.lInk)
                .accessibilityAddTraits(.isHeader)
            Spacer()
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

    /// What Ona already knows, as one quiet line: "Follicular · Day 10 · feeling steady".
    private var contextLine: String {
        var parts = [phase.name, "Day \(appState.cycleDay)", "feeling \((appState.dailyLog.mood ?? "Steady").lowercased())"]
        if !diet.isEmpty { parts.append(diet.joined(separator: ", ").lowercased()) }
        return parts.joined(separator: " · ")
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(LFont.mono(10))
            .tracking(1.4)
            .foregroundColor(.lInk3)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Build it around
    // Each benefit: its name and nutrient, then its foods as small image tiles that scroll
    // sideways to the sheet's edge. Today's focus comes first, marked "Today".
    private var buildItAround: some View {
        let rows = self.rows
        let shown = Set(rows.flatMap { $0.foods.map(\.name) })
        let extra = include.filter { !shown.contains($0) }
        let headlineKind = guide.headline(forMood: appState.dailyLog.mood).kind
        return VStack(alignment: .leading, spacing: 14) {
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(row.focus.rowTitle)
                            .font(LFont.body(14.5, weight: .medium))
                            .foregroundColor(.lInk)
                        Text(row.focus.nutrient.uppercased())
                            .font(LFont.mono(10))
                            .tracking(0.5)
                            .foregroundColor(.lInk3)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if row.focus.kind == headlineKind {
                            Text("TODAY")
                                .font(LFont.mono(9.5))
                                .tracking(0.6)
                                .foregroundColor(Color.phase(named: phase.name))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color.phaseBand(named: phase.name)))
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(row.foods, id: \.self) { food in
                                foodTile(food)
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                    .padding(.horizontal, -24)
                }
            }

            // Anything picked that isn't in the rows (rare) stays visible and removable.
            if !extra.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(extra, id: \.self) { item in
                        removableChip(item) { include.removeAll { $0 == item } }
                    }
                }
            }
        }
        .padding(.top, 14)
        .sensoryFeedback(.selection, trigger: include)
    }

    /// A small version of Today's food tile: name top left, the food's image bleeding off the
    /// corner, a plum + that turns into a tick; picked tiles fill plum.
    private func foodTile(_ food: GuideFood) -> some View {
        let on = isPicked(food.name)
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button { togglePick(food.name) } label: {
            ZStack(alignment: .topLeading) {
                if on { Color.lPlum } else { PaperBackground(phase: phase.name) }
                FoodImage(name: food.name, fallbackKind: food.icon, size: 62)
                    .shadow(color: Color(hex: "231F1B").opacity(on ? 0.35 : 0.22), radius: 3, x: 0, y: 3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .offset(x: 11, y: 12)
                Text(food.name)
                    .font(LFont.body(11.5, weight: .medium))
                    .foregroundColor(on ? .lOnPlum : .lInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: 56, alignment: .leading)
                    .padding(.top, 7)
                    .padding(.leading, 8)
                Circle()
                    .fill(on ? Color.lOnPlum : Color.lPlum)
                    .frame(width: 16, height: 16)
                    .overlay(Image(systemName: on ? "checkmark" : "plus")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(on ? .lPlum : .lOnPlum))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(6)
            }
            .frame(width: 72, height: 80)
            .clipShape(shape)
            .overlay(shape.strokeBorder(on ? Color.lPlumEdge : Color.phase(named: phase.name).opacity(0.16), lineWidth: 1))
        }
        .buttonStyle(ScaleButtonStyle())
        .accessibilityLabel(food.name)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityHint(on ? "Remove from your recipe" : "Build your recipe around it")
    }

    // MARK: Fine-tune
    // One card: what's in the kitchen and a note open in place; servings is a stepper.
    @State private var openRow: Field?

    private var fineTune: some View {
        VStack(spacing: 0) {
            disclosureRow("In your kitchen",
                          summary: appState.kitchen.isEmpty ? "Nothing yet" : appState.kitchen.joined(separator: ", "),
                          field: .kitchen)
            if openRow == .kitchen {
                VStack(alignment: .leading, spacing: 10) {
                    kitchenField
                    if !appState.kitchen.isEmpty {
                        FlowLayout(spacing: 6) {
                            ForEach(appState.kitchen, id: \.self) { item in
                                removableChip(item) { appState.kitchen.removeAll { $0 == item } }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
            }
            EdgeRule().padding(.leading, 16)
            disclosureRow("Anything else?",
                          summary: notes.isEmpty ? "Quick, spicy…" : notes,
                          field: .notes)
            if openRow == .notes {
                notesField
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
            }
            EdgeRule().padding(.leading, 16)
            servingsRow
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
        }
        .surface(radius: 18)
    }

    private func disclosureRow(_ title: String, summary: String, field: Field) -> some View {
        let open = openRow == field
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                openRow = open ? nil : field
                focused = open ? nil : field
            }
        } label: {
            HStack(spacing: 12) {
                Text(title)
                    .font(LFont.body(14))
                    .foregroundColor(.lInk)
                Spacer(minLength: 8)
                if !open {
                    Text(summary)
                        .font(LFont.body(13))
                        .foregroundColor(.lInk3)
                        .lineLimit(1)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.lInk3)
                    .rotationEffect(.degrees(open ? 90 : 0))
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(summary)
        .accessibilityHint(open ? "Collapse" : "Edit")
    }

    private var mealPicker: some View {
        HStack(spacing: 4) {
            ForEach(MealType.allCases) { m in
                let selected = meal == m
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { meal = m }
                } label: {
                    Text(m.rawValue)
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
        .sensoryFeedback(.selection, trigger: meal)
    }

    private var kitchenField: some View {
        HStack(spacing: 8) {
            TextField(text: $draft) {
                Text("Add an ingredient…").foregroundColor(.lInk3)
            }
            .font(LFont.body(14))
            .foregroundColor(.lInk)
            .focused($focused, equals: .kitchen)
            .submitLabel(.done)
            .autocorrectionDisabled()
            .onSubmit(addDraft)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .surface(radius: 12)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(focused == .kitchen ? Color.lPlum : Color.clear, lineWidth: 1))
            .accessibilityLabel("Add an ingredient you have")

            Button("Add", action: addDraft)
                .font(LFont.body(13, weight: .medium))
                .foregroundColor(.lPlum)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .raised(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func addDraft() {
        let item = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !item.isEmpty else { return }
        if !appState.kitchen.contains(where: { $0.caseInsensitiveCompare(item) == .orderedSame }) {
            appState.kitchen.append(item)
        }
        draft = ""
    }

    private func removableChip(_ text: String, remove: @escaping () -> Void) -> some View {
        Button(action: remove) {
            HStack(spacing: 6) {
                Text(text)
                    .font(LFont.body(13))
                    .foregroundColor(.lInk)
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.lInk2)
            }
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .frame(minHeight: 32)
            .raised(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove \(text)")
    }

    private var notesField: some View {
        TextField(text: $notes, axis: .vertical) {
            Text("Craving something warm, no oven, cooking for two…").foregroundColor(.lInk3)
        }
        .font(LFont.body(14))
        .foregroundColor(.lInk)
        .lineLimit(2...4)
        .focused($focused, equals: .notes)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .surface(radius: 12)
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(focused == .notes ? Color.lPlum : Color.clear, lineWidth: 1))
        .accessibilityLabel("Anything else")
    }

    private var servingsRow: some View {
        HStack {
            Text("Servings")
                .font(LFont.body(14))
                .foregroundColor(.lInk)
            Spacer()
            HStack(spacing: 4) {
                stepButton("minus", label: "Fewer servings", disabled: servings <= 1) { servings -= 1 }
                Text("\(servings)")
                    .font(LFont.body(15, weight: .medium))
                    .foregroundColor(.lInk)
                    .frame(minWidth: 36)
                    .accessibilityLabel("\(servings) serving\(servings == 1 ? "" : "s")")
                stepButton("plus", label: "More servings", disabled: servings >= 8) { servings += 1 }
            }
        }
        .sensoryFeedback(.selection, trigger: servings)
    }

    private func stepButton(_ icon: String, label: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(disabled ? .lInk3 : .lPlum)
                .frame(width: 34, height: 34)
                .raised(Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(label)
    }

    private var createBar: some View {
        VStack(spacing: 8) {
            Text(appState.aiEnabled
                 ? (include.isEmpty ? "Built around today's foods"
                                    : "Built around " + include.map { $0.lowercased() }.joined(separator: ", "))
                 : "Add an Anthropic API key in Settings to create recipes.")
                .font(LFont.body(12.5))
                .foregroundColor(.lInk2)
                .lineLimit(1)
                .truncationMode(.tail)
                .multilineTextAlignment(.center)

            Button {
                focused = nil
                addDraft()
                showResults = true
            } label: {
                Text("3 \(meal.rawValue.lowercased()) ideas")
                    .font(LFont.body(15, weight: .medium))
                    .foregroundColor(.lOnPlum)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .raisedPlum(Capsule())
            }
            .buttonStyle(ScaleButtonStyle())
            .disabled(!appState.aiEnabled)
            .opacity(appState.aiEnabled ? 1 : 0.4)
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(PaperBackground().ignoresSafeArea(edges: .bottom))
    }
}

// MARK: - Generated ideas
struct GeneratedIdeasView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss   // back to the options

    let request: RecipeRequest
    let onDone: () -> Void

    @State private var recipes: [GeneratedRecipeData] = []
    @State private var shownNames: [String] = []
    @State private var loading = false
    @State private var error: String? = nil
    @State private var openRecipe: Recipe? = nil

    private var phase: CyclePhaseInfo { appState.phaseInfo }

    private var contextLine: String {
        var parts = [phase.name, "Day \(appState.cycleDay)"]
        if let mood = appState.dailyLog.mood { parts.append(mood) }
        return parts.joined(separator: " · ").uppercased()
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(contextLine)
                        .font(LFont.mono(10))
                        .tracking(1.4)
                        .foregroundColor(.lInk3)
                    Text(request.meal.resultsTitle)
                        .font(LFont.displayRegular(34))
                        .foregroundColor(.lInk)
                        .padding(.top, 6)
                        .accessibilityAddTraits(.isHeader)

                    let inputs = request.include + request.onHand
                    if !inputs.isEmpty {
                        FlowLayout(spacing: 6) {
                            ForEach(inputs, id: \.self) { item in
                                Text(item)
                                    .font(LFont.body(12))
                                    .foregroundColor(.lInk)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.lPaper)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().strokeBorder(Color.lRule, lineWidth: 1))
                            }
                        }
                        .padding(.top, 14)
                    }

                    content.padding(.top, 24)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            bottomBar
        }
        .background(PaperBackground().ignoresSafeArea())
        .task {
            if recipes.isEmpty && !loading { await generate() }
        }
        .fullScreenCover(item: $openRecipe) { recipe in
            RecipeDetailView(recipe: recipe, currentPhase: phase.name)
                .environmentObject(appState)
        }
    }

    @ViewBuilder
    private var content: some View {
        if loading {
            HStack(spacing: 12) {
                SpinnerView()
                Text("Ona is putting ideas together…")
                    .font(LFont.body(14))
                    .italic()
                    .foregroundColor(.lInk2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .cardStyle(radius: 18)
            .accessibilityElement(children: .combine)
        } else if let error {
            VStack(alignment: .leading, spacing: 8) {
                Text("Couldn't create recipes")
                    .font(LFont.body(14, weight: .medium))
                    .foregroundColor(.lRed)
                Text(error)
                    .font(LFont.body(12.5))
                    .foregroundColor(.lInk2)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try again") { Task { await generate() } }
                    .font(LFont.body(13, weight: .medium))
                    .foregroundColor(.lPlum)
                    .frame(minHeight: 44)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .cardStyle(radius: 18)
        } else {
            VStack(spacing: 12) {
                ForEach(recipes, id: \.name) { r in
                    IdeaCard(recipe: r, meal: request.meal, phase: phase.name) {
                        openRecipe = asRecipe(r)
                    }
                }
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .medium))
                    Text("Adjust")
                        .font(LFont.body(14))
                }
                .foregroundColor(.lPlum)
                .frame(minHeight: 44)
            }
            Spacer()
            Button("Done", action: onDone)
                .font(LFont.body(15, weight: .medium))
                .foregroundColor(.lPlum)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Text("Change options")
                    .font(LFont.body(14, weight: .medium))
                    .foregroundColor(.lPlum)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .raised(Capsule())
            }
            Button { Task { await generate() } } label: {
                Text("3 more ideas")
                    .font(LFont.body(14, weight: .medium))
                    .foregroundColor(.lOnPlum)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .raisedPlum(Capsule())
            }
            .disabled(loading)
            .opacity(loading ? 0.5 : 1)
        }
        .buttonStyle(ScaleButtonStyle())
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(PaperBackground().ignoresSafeArea(edges: .bottom))
    }

    @MainActor
    private func generate() async {
        loading = true
        error = nil
        do {
            let new = try await appState.generateRecipes(request, avoid: shownNames)
            shownNames += new.map(\.name)
            withAnimation(.easeInOut(duration: 0.2)) { recipes = new }
        } catch {
            self.error = "Ona couldn't reach the kitchen just now. Check your connection and try again."
        }
        loading = false
    }

    private func asRecipe(_ r: GeneratedRecipeData) -> Recipe {
        Recipe(name: r.name,
               time: "\(request.meal.rawValue) · \(r.time)",
               why: r.why,
               ingredients: r.ingredients,
               steps: r.steps,
               icon: validIcon(r.icon),
               phase: phase.name)
    }
}

/// The icon kinds FoodIconView can draw; anything else falls back to a bowl.
func validIcon(_ icon: String?) -> String {
    let kinds: Set<String> = ["bowl", "salmon", "leaf", "seed", "cup", "fruit"]
    guard let icon, kinds.contains(icon) else { return "bowl" }
    return icon
}

// MARK: - Idea card
private struct IdeaCard: View {
    @EnvironmentObject var appState: AppState
    let recipe: GeneratedRecipeData
    let meal: MealType
    let phase: String
    let open: () -> Void

    private var isSaved: Bool { appState.savedRecipes.contains { $0.name == recipe.name } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(recipe.time.uppercased())
                        .font(LFont.mono(10))
                        .tracking(1.4)
                        .foregroundColor(.lInk3)
                    Text(recipe.name)
                        .font(LFont.displayRegular(23))
                        .foregroundColor(.lInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button(action: toggleSave) {
                    Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(.lPlum)
                        .frame(width: 44, height: 44)
                }
                .padding(.top, -8)
                .padding(.trailing, -10)
                .accessibilityLabel(isSaved ? "Remove from saved" : "Save recipe")
                .sensoryFeedback(.success, trigger: isSaved)
            }

            Text(recipe.why)
                .font(LFont.body(13.5))
                .foregroundColor(.lInk2)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)

            if let nutrients = recipe.nutrients, !nutrients.isEmpty {
                Text(nutrients.joined(separator: " · ").uppercased())
                    .font(LFont.mono(10))
                    .tracking(0.8)
                    .foregroundColor(.lInk3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
        }
        .padding(18)
        .surface(radius: 18)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture(perform: open)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "View recipe", open)
    }

    private func toggleSave() {
        if isSaved {
            appState.savedRecipes.removeAll { $0.name == recipe.name }
        } else {
            appState.savedRecipes.append(Recipe(
                name: recipe.name,
                time: "\(meal.rawValue) · \(recipe.time)",
                why: recipe.why,
                ingredients: recipe.ingredients,
                steps: recipe.steps,
                icon: validIcon(recipe.icon),
                phase: phase))
        }
    }
}
