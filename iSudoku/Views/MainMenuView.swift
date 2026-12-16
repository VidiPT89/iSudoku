import SwiftUI

struct DifficultyPicker: View {
    @EnvironmentObject var loc: Localization
    @Binding var selected: Difficulty

    var body: some View {
        VStack(spacing: 6) {
            Text(loc.t("difficultyLabel"))
                .font(.system(.caption, weight: .medium))
                .tracking(1.5)
                .foregroundColor(Theme.textFaint)
                .textCase(.uppercase)

            HStack(spacing: 2) {
                option(.easy, label: loc.t("easy"))
                option(.medium, label: loc.t("medium"))
                option(.hard, label: loc.t("hard"))
                option(.expert, label: loc.t("expert"))
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge) // four options have to share one line
            .padding(3)
            .background(Capsule().fill(Theme.bgPanel).overlay(Capsule().stroke(Theme.border, lineWidth: 1)))
        }
    }

    private func option(_ value: Difficulty, label: String) -> some View {
        Button(action: { selected = value }) {
            Text(label)
                .font(.system(.subheadline, weight: .medium))
                .foregroundColor(selected == value ? Theme.bg : Theme.textFaint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Capsule().fill(selected == value ? Theme.accent : Color.clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == value ? .isSelected : [])
    }
}

struct MainMenuView: View {
    @EnvironmentObject var loc: Localization
    let hasSave: Bool
    let dailyDone: Bool
    let streak: Int
    @Binding var selectedDifficulty: Difficulty
    let onPlay: () -> Void
    let onContinue: () -> Void
    let onDaily: () -> Void
    let onStats: () -> Void
    let onSettings: () -> Void
    let onChallenges: () -> Void
    let onAcademy: () -> Void
    let onHowToPlay: () -> Void

    var body: some View {
        ZStack {
            BackgroundGlow()

            GeometryReader { geometry in
              ScrollView {
               VStack(spacing: 16) {
                Spacer(minLength: 28)

                Text(loc.t("menuTag"))
                    .font(.scaled(12, .bold))
                    .tracking(2)
                    .foregroundColor(Theme.accent)

                BrandLogo(size: 44)

                Text(loc.t("menuSubtitle"))
                    .font(.system(.body))
                    .foregroundColor(Theme.textDim)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                DifficultyPicker(selected: $selectedDifficulty)
                    .padding(.top, 6)

                VStack(spacing: 12) {
                    if hasSave {
                        Button(loc.t("continueGame"), action: onContinue)
                            .buttonStyle(PrimaryButtonStyle())
                        Button(loc.t("play"), action: onPlay)
                            .buttonStyle(SecondaryButtonStyle())
                    } else {
                        Button(loc.t("play"), action: onPlay)
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    Button(action: onDaily) {
                        HStack(spacing: 8) {
                            Image(systemName: dailyDone ? "checkmark.circle.fill" : "calendar")
                                .foregroundColor(dailyDone ? Theme.ok : Theme.accent)
                            Text(loc.t("daily"))
                            if streak > 0 {
                                Label("\(streak)", systemImage: "flame.fill")
                                    .labelStyle(.titleAndIcon)
                                    .font(.system(.subheadline, weight: .bold))
                                    .foregroundColor(Theme.accent)
                            }
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel(loc.t("daily"))
                    .accessibilityValue(loc.t(dailyDone ? "dailyDoneShort" : "dailyNotDone") + (streak > 0 ? ", \(loc.t("streak")): \(streak)" : ""))
                    Button(loc.t("academy"), action: onAcademy)
                        .buttonStyle(SecondaryButtonStyle())
                    Button(loc.t("challenges"), action: onChallenges)
                        .buttonStyle(SecondaryButtonStyle())
                    HStack(spacing: 12) {
                        Button(loc.t("stats"), action: onStats)
                            .buttonStyle(GhostButtonStyle())
                        Button(loc.t("howToPlay"), action: onHowToPlay)
                            .buttonStyle(GhostButtonStyle())
                    }
                    .frame(maxWidth: 340)
                }
                .padding(.top, 10)

                Spacer(minLength: 28)
                FooterCredits()
               }
               .padding(.horizontal, 24)
               .padding(.top, 24)
               .frame(maxWidth: .infinity, minHeight: geometry.size.height)
              }
            }
            VStack {
                HStack {
                    Spacer()
                    CircleIconButton(systemName: "gearshape.fill", label: loc.t("settings"), action: onSettings)
                        .padding(.top, 14).padding(.trailing, 16)
                }
                Spacer()
            }
        }
    }
}
