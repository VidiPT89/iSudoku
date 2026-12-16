import SwiftUI

/// Everything the app already records, in one place: free play by difficulty, challenges, the
/// daily puzzle and the Academy.
struct StatsScreen: View {
    @EnvironmentObject var loc: Localization
    let challenges: ChallengeProgress
    let daily: DailyProgress
    let academy: AcademyProgress
    let onBack: () -> Void

    private let entries = Leaderboard.loadAll()

    var body: some View {
        ScreenScaffold(title: loc.t("stats"), onBack: onBack) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(text: loc.t("statsClassic"))
                ForEach(Difficulty.allCases, id: \.self) { difficulty in
                    if difficulty != Difficulty.allCases.first { Divider() }
                    classic(difficulty)
                }
                Text(loc.t("statsFootnote")).font(.system(.caption)).foregroundColor(Theme.textFaint)
            }
            .cardStyle()

            group(loc.t("challengesTitle"), [(loc.t("levelReached"), "\(challenges.highestUnlocked)"), (loc.t("starsLabel"), "\(challenges.totalStars)")])
            group(loc.t("daily"), [(loc.t("statsDailyDone"), "\(daily.results.count)"),
                                   (loc.t("streak"), "\(daily.currentStreak(today: DailyPuzzle.key()))"),
                                   (loc.t("bestStreak"), "\(daily.bestStreak)")])
            let mastered = Lesson.allCases.filter { academy.record($0).mastery >= AcademyProgress.masteryGoal }.count
            group(loc.t("academy"), [(loc.t("statsMastered"), "\(mastered)/\(Lesson.allCases.count)")])
        }
    }

    private func classic(_ difficulty: Difficulty) -> some View {
        let entry = entries[difficulty.rawValue] ?? LeaderboardEntry()
        return VStack(alignment: .leading, spacing: 6) {
            Text(loc.t(difficulty.rawValue)).font(.system(.headline)).foregroundColor(Theme.text)
            line(loc.t("statsWins"), "\(entry.wins ?? 0)")
            line(loc.t("bestTime"), entry.bestTimeSeconds.map(formattedTime) ?? "–")
            line(loc.t("statsAverage"), entry.averageSeconds.map(formattedTime) ?? "–")
            line(loc.t("bestHints"), entry.bestHints.map(String.init) ?? "–")
        }
    }

    private func group(_ title: String, _ lines: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: title)
            ForEach(lines, id: \.0) { line($0.0, $0.1) }
        }
        .cardStyle()
    }

    private func line(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundColor(Theme.textDim)
            Spacer()
            Text(value).fontWeight(.semibold).foregroundColor(Theme.text).monospacedDigit()
        }
        .font(.system(.subheadline))
        .accessibilityElement(children: .combine)
    }
}
