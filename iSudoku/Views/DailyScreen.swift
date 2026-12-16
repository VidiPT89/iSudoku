import SwiftUI

/// Home of the daily puzzle: today's state, the streaks and the last weeks at a glance.
struct DailyScreen: View {
    @EnvironmentObject var loc: Localization
    let today: String
    let progress: DailyProgress
    /// Day of the puzzle left unfinished, which may be an earlier one.
    let savedDay: String?
    let onBack: () -> Void
    let onContinue: () -> Void
    let onPlay: () -> Void

    private static let weeksShown = 5

    var body: some View {
        ScreenScaffold(title: loc.t("daily"), onBack: onBack) {
            Text(loc.t("dailySubtitle"))
                .font(.system(.footnote))
                .foregroundColor(Theme.textDim)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 12) {
                Text(longDate).font(.system(.headline)).foregroundColor(Theme.text)
                if let difficulty = DailyPuzzle.difficulty(key: today) {
                    Text(loc.t(difficulty.rawValue)).font(.system(.subheadline, weight: .semibold)).foregroundColor(Theme.accent)
                }
                if let result = progress.results[today] {
                    Label(loc.t("dailyDone"), systemImage: "checkmark.circle.fill")
                        .font(.system(.subheadline, weight: .medium))
                        .foregroundColor(Theme.ok)
                    Text("\(loc.t("time")): \(formattedTime(result.timeSeconds)) · \(loc.t("finalHints")): \(result.hintsUsed)")
                        .font(.system(.footnote))
                        .foregroundColor(Theme.textDim)
                } else {
                    if savedDay == today {
                        Button(loc.t("dailyContinue"), action: onContinue).buttonStyle(PrimaryButtonStyle())
                    } else {
                        Button(loc.t("dailyPlay"), action: onPlay).buttonStyle(PrimaryButtonStyle())
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .cardStyle()

            if let savedDay, savedDay != today, let number = DailyPuzzle.dayNumber(key: savedDay) {
                VStack(spacing: 12) {
                    Text(loc.fill("dailyPending", ["date": text(number, Date.FormatStyle().day().month(.wide))]))
                        .font(.system(.footnote))
                        .foregroundColor(Theme.textDim)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(loc.t("dailyPendingContinue"), action: onContinue).buttonStyle(SecondaryButtonStyle())
                }
                .frame(maxWidth: .infinity)
                .cardStyle()
            }

            HStack(spacing: 12) {
                StatTile(label: loc.t("streak"), value: "\(progress.currentStreak(today: today))")
                StatTile(label: loc.t("bestStreak"), value: "\(progress.bestStreak)")
            }

            calendar.cardStyle()
        }
    }

    private var todayNumber: Int { DailyPuzzle.dayNumber(key: today) ?? 0 }

    private func text(_ day: Int, _ style: Date.FormatStyle) -> String {
        var style = style
        style.timeZone = TimeZone(identifier: "UTC")!
        style.locale = loc.locale
        return Date(timeIntervalSince1970: Double(day) * 86_400).formatted(style)
    }

    private var longDate: String {
        text(todayNumber, Date.FormatStyle().weekday(.wide).day().month(.wide)).capitalizedFirst
    }

    /// Whole weeks, Monday first, ending with the current one.
    private var calendar: some View {
        let monday = todayNumber - DailyPuzzle.weekday(dayNumber: todayNumber) - 7 * (Self.weeksShown - 1)
        return VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    Text(text(monday + i, Date.FormatStyle().weekday(.narrow)))
                        .font(.system(.caption, weight: .semibold))
                        .foregroundColor(Theme.textFaint)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            ForEach(0..<Self.weeksShown, id: \.self) { week in
                HStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { i in day(monday + week * 7 + i) }
                }
            }
        }
    }

    private func day(_ number: Int) -> some View {
        let done = progress.results[DailyPuzzle.key(dayNumber: number)] != nil
        let isToday = number == todayNumber
        return Text(text(number, Date.FormatStyle().day()))
            .font(.system(.subheadline, weight: done || isToday ? .bold : .regular))
            .foregroundColor(done ? Theme.bg : number > todayNumber ? Theme.textFaint.opacity(0.5) : Theme.textDim)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(RoundedRectangle(cornerRadius: 8).fill(done ? Theme.accent : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isToday ? Theme.accent : Color.clear, lineWidth: 1.5))
            .accessibilityLabel(text(number, Date.FormatStyle().day().month(.wide)))
            .accessibilityValue(loc.t(done ? "dailyDoneShort" : "dailyNotDone"))
            .accessibilityHidden(number > todayNumber)
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
