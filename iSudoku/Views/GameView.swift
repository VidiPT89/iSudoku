import StoreKit
import SwiftUI

private enum ModalKind {
    case none, win, challengeWin, dailyWin, confirmRestart
}

struct GameView: View {
    static let digitFirstKey = "isudoku-digit-first"

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @AppStorage(SoundManager.enabledKey) private var soundOn = true
    @AppStorage(Self.digitFirstKey) private var digitFirst = false
    @EnvironmentObject var loc: Localization
    @ObservedObject var engine: GameEngine
    let onExit: () -> Void
    let onNewGame: () -> Void
    var onNextChallenge: () -> Void = {}
    var onChallengeLevels: () -> Void = {}
    var onChallengeWin: (_ level: Int, _ stars: Int, _ elapsedSeconds: Double) -> Void = { _, _, _ in }
    /// Opens the Academy lesson for the technique the latest hint used.
    var onPractise: (Lesson) -> Void = { _ in }
    /// Same, from the summary of a finished puzzle: there is no game to come back to.
    var onPractiseAfterWin: (Lesson) -> Void = { _ in }

    @State private var modal: ModalKind = .none
    @State private var toastMessage: String?
    @State private var shakeTokens: [Int: Int] = [:]
    @State private var recordEntry: LeaderboardEntry = LeaderboardEntry(bestTimeSeconds: nil, bestHints: nil)
    @State private var isNewBestTime = false
    @State private var isNewBestHints = false
    @State private var challengeOutcome: ChallengeOutcome? = nil
    @State private var challengeStars = 0
    @State private var dailyProgress = DailyProgress()
    @State private var techniques: [Lesson] = []
    @State private var practiseNext: Lesson?
    @State private var armedDigit: Int?
    @State private var toastID = 0

    /// The digit being held, when the player chose to pick digits before cells.
    private var heldDigit: Int? { digitFirst ? armedDigit : nil }

    private var summary: TechniqueSummary {
        TechniqueSummary(techniques: techniques, practise: practiseNext, onPractise: { modal = .none; onPractiseAfterWin($0) })
    }

    var body: some View {
        ZStack {
            BackgroundGlow()

            GeometryReader { geometry in
                Group {
                    if geometry.isSideBySide { landscape(geometry) } else { portrait(geometry) }
                }
                .background(arrowKeyShortcuts)
            }
            .disabled(modal != .none)
            .accessibilityHidden(modal != .none)

            if let message = toastMessage {
                VStack {
                    Spacer()
                    ToastView(message: message).padding(.bottom, 24)
                }
                .zIndex(500)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            switch modal {
            case .win:
                WinModalView(
                    time: formattedTime(engine.elapsedSeconds),
                    hintsUsed: engine.hintsUsed,
                    bestTime: recordEntry.bestTimeSeconds.map(formattedTime) ?? "–",
                    bestHints: recordEntry.bestHints.map { "\($0)" } ?? "–",
                    isNewBestTime: isNewBestTime,
                    isNewBestHints: isNewBestHints,
                    summary: summary,
                    onPlayAgain: { performRestart() },
                    onMenu: { modal = .none; askForReview(); onExit() }
                ).zIndex(600)
            case .challengeWin:
                ChallengeWinModalView(
                    level: engine.challengeLevel ?? 0,
                    stars: challengeStars,
                    bestStars: challengeOutcome?.bestStars ?? challengeStars,
                    time: formattedTime(engine.elapsedSeconds),
                    bestTime: formattedTime(challengeOutcome?.bestTimeSeconds ?? engine.elapsedSeconds),
                    isNewBestTime: challengeOutcome?.isNewBestTime ?? false,
                    unlockedNext: challengeOutcome?.unlockedNext ?? false,
                    summary: summary,
                    onNextLevel: { modal = .none; onNextChallenge() },
                    onLevels: { modal = .none; onChallengeLevels() }
                ).zIndex(600)
            case .dailyWin:
                DailyWinModalView(
                    time: formattedTime(engine.elapsedSeconds),
                    hintsUsed: engine.hintsUsed,
                    streak: dailyProgress.currentStreak(today: DailyPuzzle.key()),
                    bestStreak: dailyProgress.bestStreak,
                    isToday: engine.dailyKey == DailyPuzzle.key(),
                    shareText: dailyShareText,
                    summary: summary,
                    onMenu: { modal = .none; askForReview(); onExit() }
                ).zIndex(600)
            case .confirmRestart:
                ConfirmModalView(
                    title: loc.t(engine.mode == .daily ? "confirmRestartDailyTitle" : "confirmRestartTitle"),
                    message: loc.t(engine.mode == .daily ? "confirmRestartDailyBody" : "confirmRestartBody"),
                    onYes: { performRestart() },
                    onCancel: { modal = .none }
                ).zIndex(600)
            case .none:
                EmptyView()
            }
        }
        .onAppear { if scenePhase == .active { engine.resume() }; persist() }
        .onChange(of: scenePhase) { phase in
            if phase == .active && modal == .none { engine.resume() }
            else { engine.pause(); persist() }
        }
        .onChange(of: modal) { value in
            if value == .none && scenePhase == .active { engine.resume() }
            else { engine.pause(); persist() }
        }
    }

    // MARK: - Layout

    private func portrait(_ geometry: GeometryProxy) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                    .padding(.top, 8)
                modeLabel
                    .padding(.top, 8)
                Spacer(minLength: 12)
                board
                    .frame(maxWidth: min(wide(geometry) ? 820 : 528, max(240, geometry.size.height - (engine.lastHint == nil ? 310 : 400))))
                hintBlock
                Spacer(minLength: 14)
                actionRow
                pad
                    .padding(.top, 14)
                    .padding(.bottom, 16)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: wide(geometry) ? 860 : 560)
            .frame(maxWidth: .infinity)
        }
    }

    /// The board takes the full height and the controls sit next to it.
    private func landscape(_ geometry: GeometryProxy) -> some View {
        let side = geometry.sideBySideBoard
        return HStack(spacing: 16) {
            board.frame(width: side, height: side)
            ScrollView {
                VStack(spacing: 8) {
                    header
                    modeLabel
                    hintBlock
                    actionRow
                    pad
                }
                .padding(.vertical, 6)
                .frame(maxWidth: 460, minHeight: geometry.size.height)
            }
            .frame(maxWidth: 460)
        }
        .padding(.horizontal, 8)
        .frame(width: geometry.size.width, height: geometry.size.height)
    }

    private var modeLabel: some View {
        Text(modeLine)
            .font(.system(.caption, weight: .medium))
            .foregroundColor(Theme.textDim)
    }

    private var board: some View {
        SudokuGridView(
            cells: engine.cells,
            selectedIndex: engine.selectedIndex,
            shakeTokens: shakeTokens,
            hintUnit: engine.lastHint?.highlight ?? [],
            armedDigit: heldDigit,
            onCellTap: handleTap
        )
    }

    @ViewBuilder
    private var hintBlock: some View {
        if let hint = engine.lastHint {
            hintExplanation(loc.hintExplanation(hint))
                .padding(.top, 10)
            if let lesson = Lesson.practising(hint) {
                Button(action: { onPractise(lesson) }) {
                    Label("\(loc.t("practiseTechnique")): \(loc.t("lesson_\(lesson.rawValue)_Name"))", systemImage: "graduationcap")
                        .font(.system(.footnote, weight: .semibold))
                        .foregroundColor(Theme.accent)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var pad: some View {
        NumberPadView(
            remainingCounts: (1...9).map { engine.remainingCount(for: $0) },
            notesMode: engine.notesMode,
            armedDigit: heldDigit,
            onDigit: handleDigit,
            onErase: handleErase
        )
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 6) {
            CircleIconButton(systemName: "chevron.left", label: loc.t(engine.mode == .classic ? "backToMenu" : engine.mode == .challenge ? "backToLevels" : "back")) { onExit() }

            HStack(spacing: 0) {
                if let level = engine.challengeLevel {
                    statGroup(loc.t("level")) { Text("\(level)") }
                }
                statGroup(loc.t("time")) {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(formattedTime(engine.elapsedSeconds))
                    }
                }
                statGroup(loc.t("moves")) { Text("\(engine.moves)") }
                statGroup(loc.t("hintsLeft")) { Text("\(engine.hintsRemaining)") }
            }
            .frame(maxWidth: .infinity)

            CircleIconButton(systemName: soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill", label: loc.t("sound")) { soundOn.toggle() }
                .accessibilityValue(loc.t(soundOn ? "on" : "off"))
            CircleIconButton(systemName: "arrow.clockwise", label: loc.t(engine.mode == .daily ? "confirmRestartDailyTitle" : "newGame")) { modal = .confirmRestart }
        }
    }

    private func hintExplanation(_ text: String) -> some View {
        Text(text)
            .font(.system(.footnote))
            .foregroundColor(Theme.textDim)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.bgPanel))
            .overlay(alignment: .leading) { Rectangle().fill(Theme.accent).frame(width: 3) }
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    /// iPad and wide Mac windows get a larger board instead of a phone-sized one in empty space.
    private func wide(_ geometry: GeometryProxy) -> Bool { geometry.size.width >= 700 }

    /// Difficulty band, plus the mistake count that drives challenge stars.
    private var modeLine: String {
        let band = loc.t(engine.difficulty.rawValue)
        if engine.mode == .daily { return "\(loc.t("daily")) · \(band)" }
        return engine.isChallenge ? "\(band) · \(loc.t("mistakes")): \(engine.wrongMoves)" : band
    }

    /// Invisible buttons so a hardware keyboard (Mac, iPad) can move the selection.
    private var arrowKeyShortcuts: some View {
        ZStack {
            Button("") { moveSelection(rows: -1, cols: 0) }.keyboardShortcut(.upArrow, modifiers: [])
            Button("") { moveSelection(rows: 1, cols: 0) }.keyboardShortcut(.downArrow, modifiers: [])
            Button("") { moveSelection(rows: 0, cols: -1) }.keyboardShortcut(.leftArrow, modifiers: [])
            Button("") { moveSelection(rows: 0, cols: 1) }.keyboardShortcut(.rightArrow, modifiers: [])
            // Digit-first play without a mouse: Return puts the held digit in the selected cell.
            Button("") { if let selected = engine.selectedIndex { handleTap(selected) } }
                .keyboardShortcut(.return, modifiers: [])
                .disabled(heldDigit == nil)
        }
        .opacity(0)
        .accessibilityHidden(true)
    }

    private func statGroup<V: View>(_ label: String, @ViewBuilder value: () -> V) -> some View {
        VStack(spacing: 2) {
            value().font(.system(.subheadline, weight: .medium)).foregroundColor(Theme.text).monospacedDigit()
            Text(label).font(.system(.caption2, weight: .medium)).foregroundColor(Theme.textFaint)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Action row

    private var actionRow: some View {
        HStack(spacing: 8) {
            actionButton(
                icon: "pencil",
                activeIcon: "pencil.circle.fill",
                label: loc.t("notes"),
                active: engine.notesMode,
                disabled: false,
                action: { engine.toggleNotesMode(); persist() }
            )
            .keyboardShortcut("n", modifiers: [])
            actionButton(
                icon: "square.grid.3x3",
                label: loc.t("autoNotes"),
                active: false,
                disabled: false,
                action: { handleResult(engine.fillNotes()) }
            )
            .accessibilityLabel(loc.t("autoNotesLabel"))
            .keyboardShortcut("n", modifiers: .shift)
            actionButton(
                icon: "arrow.uturn.backward",
                label: loc.t("undo"),
                active: false,
                disabled: !engine.canUndo,
                action: performUndo
            )
            .keyboardShortcut("z", modifiers: .command)
            actionButton(
                icon: "lightbulb",
                activeIcon: "lightbulb.fill",
                label: engine.lastHint?.revealed == false ? loc.t("reveal") : "\(loc.t("hint")) (\(engine.hintsRemaining))",
                active: engine.lastHint?.revealed == false,
                disabled: false,
                action: performHint
            )
        }
    }

    private func actionButton(icon: String, activeIcon: String? = nil, label: String, active: Bool, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: active ? activeIcon ?? icon : icon)
                    .font(.system(size: 20))
                Text(label).font(.system(.caption, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundColor(disabled ? Theme.textFaint : (active ? Theme.accentLight : Theme.textDim))
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(RoundedRectangle(cornerRadius: 10).fill(active ? Theme.selectedCellBg : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(active ? Theme.accent : Color.clear, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
        .disabled(disabled)
    }

    // MARK: - Actions

    private func persist() {
        SaveStore.save(engine)
    }

    private func handleResult(_ result: SudokuResult) {
        switch result {
        case .digitEntered(let index, _):
            SoundManager.digitEnter()
            persist()
            if engine.cells[index].isConflict {
                SoundManager.conflict()
                shakeTokens[index, default: 0] += 1
            }
        case .noteToggled:
            SoundManager.digitEnter()
            persist()
        case .notesFilled:
            SoundManager.hint()
            persist()
            showToast(loc.t("notesFilled"))
        case .cellCleared:
            persist()
        case .undone:
            persist()
        case .hintRevealed:
            SoundManager.hint()
            persist()
            announceHint()
        case .hintClue:
            announceHint()
        case .hintExhausted:
            showToast(loc.t("noHintsLeft"))
        case .won:
            SoundManager.win()
            SaveStore.clear(engine.mode)
            armedDigit = nil
            techniques = Lesson.needed(for: engine.givens)
            let academy = AcademyStore().load()
            practiseNext = techniques.last { academy.record($0).mastery < AcademyProgress.masteryGoal }
            if let day = engine.dailyKey {
                dailyProgress = DailyStore.recordWin(key: day, timeSeconds: engine.elapsedSeconds, hintsUsed: engine.hintsUsed)
                withAnimation(Theme.ease) { modal = .dailyWin }
            } else if let level = engine.challengeLevel {
                let elapsed = engine.elapsedSeconds
                let stars = starsFor(wrongMoves: engine.wrongMoves, hintsUsed: engine.hintsUsed)
                challengeStars = stars
                challengeOutcome = ChallengeStore().recordWin(level: level, elapsedSeconds: elapsed, stars: stars)
                onChallengeWin(level, stars, elapsed)
                withAnimation(Theme.ease) { modal = .challengeWin }
            } else {
                let outcome = Leaderboard.recordCompletion(
                    difficulty: engine.difficulty,
                    timeSeconds: engine.elapsedSeconds,
                    hintsUsed: engine.hintsUsed
                )
                recordEntry = outcome.entry
                isNewBestTime = outcome.newBestTime
                isNewBestHints = outcome.newBestHints
                withAnimation(Theme.ease) { modal = .win }
            }
        case .cellSelected, .ignored:
            break
        }
    }

    private func handleTap(_ index: Int) {
        handleResult(engine.selectCell(index))
        guard let digit = heldDigit, !engine.cells[index].isGiven else { return }
        if engine.cells[index].value == digit {
            handleResult(engine.clearCell())
        } else if engine.cells[index].value == nil {
            handleResult(engine.enterDigit(digit))
        }
    }

    private func moveSelection(rows: Int, cols: Int) {
        let current = engine.selectedIndex ?? 0
        let row = min(8, max(0, current / 9 + rows))
        let col = min(8, max(0, current % 9 + cols))
        handleResult(engine.selectCell(row * 9 + col))
    }

    private func handleDigit(_ digit: Int) {
        if digitFirst {
            armedDigit = armedDigit == digit ? nil : digit
        } else {
            handleResult(engine.enterDigit(digit))
        }
    }

    private func handleErase() {
        handleResult(engine.clearCell())
    }

    private func performUndo() {
        handleResult(engine.undo())
    }

    /// First press shows a free clue; pressing again while it is showing reveals the cell.
    private func performHint() {
        handleResult(engine.lastHint?.revealed == false ? engine.hint() : engine.clue())
    }

    /// The system decides whether to show its rating request; only worth asking once the player
    /// has finished a few puzzles.
    private func askForReview() {
        let wins = Leaderboard.loadAll().values.reduce(0) { $0 + ($1.wins ?? 0) } + DailyStore.load().results.count
        if [5, 25, 100].contains(wins) { requestReview() }
    }

    private var dailyShareText: String {
        let day = engine.dailyKey.flatMap(DailyPuzzle.dayNumber).map(loc.dayAndMonth) ?? ""
        return loc.fill("dailyShareText", [
            "date": day, "time": formattedTime(engine.elapsedSeconds), "hints": "\(engine.hintsUsed)",
            "streak": "\(dailyProgress.currentStreak(today: DailyPuzzle.key()))",
        ])
    }

    private func performRestart() {
        modal = .none
        armedDigit = nil
        onNewGame()
    }

    private func announceHint() {
        if let hint = engine.lastHint { Announcer.say(loc.hintExplanation(hint)) }
    }

    private func showToast(_ message: String) {
        Announcer.say(message)
        toastID += 1
        let id = toastID
        withAnimation { toastMessage = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            guard id == toastID else { return } // a newer message is showing
            withAnimation { toastMessage = nil }
        }
    }
}

extension GeometryProxy {
    /// Wide enough to put the controls next to the board instead of under it: iPhone and iPad on
    /// their side, wide Mac windows.
    var isSideBySide: Bool { size.width > size.height * 1.2 }

    /// Board side in that layout.
    var sideBySideBoard: CGFloat { min(size.height - 12, size.width * 0.58) }
}
