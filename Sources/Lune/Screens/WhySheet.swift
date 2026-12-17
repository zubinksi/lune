import SwiftUI

// MARK: - Why sheet
// Opened from the phase name on Today. One page per phase in cycle order, opening on hers;
// swipe for the phases before and after. Each page: the name and its days, what's happening,
// what she might notice, what helps (the phase's lead foods) and why these foods.
struct WhySheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    private let order = ["Menstrual", "Follicular", "Ovulatory", "Luteal"]
    @State private var page: String = ""

    private var current: String { appState.phaseInfo.name }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                dayLine
                Spacer(minLength: 8)
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.lInk)
                        .frame(width: 36, height: 36)
                        .raised(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ScaleButtonStyle())
                .accessibilityLabel("Close")
            }
            .padding(.leading, 24)
            .padding(.trailing, 14)
            .padding(.top, 14)

            pageDots
                .padding(.horizontal, 24)
                .padding(.top, 6)

            TabView(selection: $page) {
                ForEach(order, id: \.self) { name in
                    PhasePage(name: name, current: name == current)
                        .tag(name)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .background(PaperBackground().ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground { PaperBackground() }
        .onAppear { if page.isEmpty { page = current } }
        .sensoryFeedback(.selection, trigger: page)
    }

    /// Where she is, fixed above the pages: "Day 10 of 32 · next period around Jan 9".
    private var dayLine: some View {
        let daysLeft = max(appState.cycleLength - appState.cycleDay + 1, 1)
        let next = Calendar.current.date(byAdding: .day, value: daysLeft, to: Date()) ?? Date()
        let nextText = next.formatted(.dateTime.month(.abbreviated).day())
        return (Text("Day \(appState.cycleDay) of \(appState.cycleLength)")
                    .font(LFont.body(13.5, weight: .medium))
                    .foregroundColor(.lInk)
                + Text(" · next period around \(nextText)")
                    .font(LFont.body(13.5))
                    .foregroundColor(.lInk2))
            .lineLimit(1)
            .minimumScaleFactor(0.85)
    }

    /// One dot per phase in cycle order; the page showing is a longer bar in its phase's color.
    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(order, id: \.self) { name in
                let on = name == page
                Capsule()
                    .fill(on ? Color.phase(named: name) : Color.lInk.opacity(0.15))
                    .frame(width: on ? 18 : 6, height: 6)
            }
        }
        .animation(.easeOut(duration: 0.2), value: page)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(page) phase, \((order.firstIndex(of: page) ?? 0) + 1) of \(order.count). Swipe for other phases.")
    }
}

private struct PhasePage: View {
    @EnvironmentObject var appState: AppState
    let name: String
    let current: Bool

    private var detail: PhaseDetail? { phaseDetails[name] }
    private var ink: Color { Color.phase(named: name) }

    /// Fitted to her cycle length: "Days 6–17 of 32".
    private var days: String {
        let range = phaseRange(name, length: appState.cycleLength)
        return "Days \(range.lowerBound)–\(range.upperBound) of \(appState.cycleLength)"
    }

    /// How far off this phase is, for the phases that aren't hers right now.
    private var startsIn: String? {
        guard !current else { return nil }
        let start = phaseRange(name, length: appState.cycleLength).lowerBound
        var inDays = start - appState.cycleDay
        if inDays <= 0 { inDays += appState.cycleLength }
        return inDays == 1 ? "Tomorrow" : "In \(inDays) days"
    }

    private var lead: NutritionFocus? { phaseGuides[name]?.focuses[.lead] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let startsIn {
                    Text(startsIn.uppercased())
                        .font(LFont.mono(10.5))
                        .tracking(0.8)
                        .foregroundColor(ink)
                        .padding(.bottom, 2)
                }
                Text(name)
                    .font(LFont.displayRegular(40))
                    .foregroundColor(.lInk)
                    .accessibilityAddTraits(.isHeader)
                Text(days.uppercased())
                    .font(LFont.mono(10.5))
                    .tracking(0.8)
                    .foregroundColor(.lInk3)
                    .padding(.top, 4)

                if let detail {
                    heading("What's happening").padding(.top, 24)
                    paragraph(detail.hormones)

                    heading("You might notice").padding(.top, 20)
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(detail.youMightNotice, id: \.self) { item in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Circle()
                                    .fill(ink)
                                    .frame(width: 5, height: 5)
                                    .alignmentGuide(.firstTextBaseline) { d in d[.bottom] + 3 }
                                Text(item)
                                    .font(LFont.body(14))
                                    .foregroundColor(.lInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.top, 8)
                }

                if let lead {
                    heading("What helps").padding(.top, 22)
                    paragraph(lead.why)
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(lead.foods(for: appState.profile.diet, limit: 4), id: \.self) { food in
                            VStack(alignment: .leading, spacing: 5) {
                                ZStack {
                                    PaperBackground(phase: name)
                                    FoodImage(name: food.name, fallbackKind: food.icon, size: 76)
                                        .shadow(color: Color(hex: "231F1B").opacity(0.2), radius: 2, x: 0, y: 3)
                                        .offset(x: 10, y: 12)
                                }
                                .frame(width: 72, height: 72)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                Text(food.name)
                                    .font(LFont.body(12))
                                    .foregroundColor(.lInk2)
                                    .lineLimit(2)
                                    .frame(width: 72, alignment: .leading)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.top, 12)
                }

                if let detail {
                    heading("Why these foods").padding(.top, 22)
                    paragraph(detail.nutritionFocus)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(LFont.body(15, weight: .medium))
            .foregroundColor(.lInk)
            .accessibilityAddTraits(.isHeader)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(LFont.body(14))
            .foregroundColor(.lInk2)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 6)
    }
}
