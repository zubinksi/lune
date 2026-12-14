import SwiftUI

// MARK: - Why these foods
// The background the Today screen leaves out: what the phase is doing,
// what she might notice, why these foods, and what's coming next.
struct WhySheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    private var phase: CyclePhaseInfo { appState.phaseInfo }
    private var detail: PhaseDetail? { phaseDetails[phase.name] }

    private var comingUp: String {
        let next = nextPhase(after: appState.cycleDay, length: appState.cycleLength)
        let days = next.inDays == 1 ? "tomorrow" : "in about \(next.inDays) days"
        if next.name == "Menstrual" {
            let ironFoods = phaseGuides["Menstrual"]?.focuses[.lead]?
                .foods(for: appState.profile.diet, limit: 2)
                .map { $0.name.lowercased() } ?? []
            let tip = ironFoods.isEmpty ? "" : " Iron-rich foods like \(ironFoods.joined(separator: " and ")) will help then."
            return "Your period is likely \(days).\(tip)"
        }
        return "Your \(next.name.lowercased()) phase starts \(days)."
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(phase.name) phase")
                            .font(LFont.displayRegular(34))
                            .foregroundColor(.lInk)
                            .accessibilityAddTraits(.isHeader)
                        Text("\(detail?.days ?? "") · you're on day \(appState.cycleDay)")
                            .font(LFont.body(13.5))
                            .foregroundColor(.lInk2)
                    }
                    Spacer()
                    Button("Done") { dismiss() }
                        .font(LFont.body(15, weight: .medium))
                        .foregroundColor(.lPlum)
                        .frame(minHeight: 44)
                }

                if let detail {
                    section("What's happening") {
                        paragraph(detail.hormones)
                    }

                    section("You might notice") {
                        VStack(alignment: .leading, spacing: 7) {
                            ForEach(detail.youMightNotice, id: \.self) { item in
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Circle()
                                        .fill(Color.phase(named: phase.name))
                                        .frame(width: 5, height: 5)
                                        .alignmentGuide(.firstTextBaseline) { d in d[.bottom] + 4 }
                                    Text(item)
                                        .font(LFont.body(15))
                                        .foregroundColor(.lInk)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }

                    section("Why these foods") {
                        paragraph(detail.nutritionFocus)
                    }
                    .padding(16)
                    .background(Color.lPaper)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.lRule, lineWidth: 1))
                }

                section("Coming up") {
                    paragraph(comingUp)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 32)
        }
        .background(PaperBackground().ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.lCream)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(LFont.body(13, weight: .medium))
                .foregroundColor(.lInk3)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(LFont.body(15))
            .foregroundColor(.lInk)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
    }
}
