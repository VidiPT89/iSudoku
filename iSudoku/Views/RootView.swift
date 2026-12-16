import SwiftUI

enum AppScreen {
    case splash, menu, howToPlay, game, levels, academy, lesson, daily, stats, settings
}

final class DifficultyStore: ObservableObject {
    @Published var value: Difficulty {
        didSet { UserDefaults.standard.set(value.rawValue, forKey: "isudoku-difficulty") }
    }

    init() {
        if let stored = UserDefaults.standard.string(forKey: "isudoku-difficulty"), let d = Difficulty(rawValue: stored) {
            value = d
        } else {
            value = .easy
        }
    }
}

struct RootView: View {
    @StateObject private var loc = Localization.shared
    @StateObject private var engine = GameEngine()
    @StateObject private var difficultyStore = DifficultyStore()
    @State private var screen: AppScreen = .splash
    @State private var hasSave = SaveStore.load(.classic) != nil
    @State private var savedLevel = SaveStore.load(.challenge)?.challengeLevel
    @State private var dailyProgress = DailyStore.load()
    @State private var today = DailyPuzzle.key()
    /// Set while asking whether a new game may replace the unfinished one of the same mode.
    @State private var pendingStart: PendingStart?
    @Environment(\.scenePhase) private var scenePhase
    @State private var challengeProgress = ChallengeStore().load()
    @State private var academyProgress = AcademyStore().load()
    @State private var lesson: Lesson = .hiddenSingle
    /// Where the lesson's back button goes: the Academy, or the game whose hint opened it.
    @State private var lessonReturn: AppScreen = .academy

    private let challengeStore = ChallengeStore()

    private enum PendingStart {
        case classic, challenge(Int), daily
        var isDaily: Bool { if case .daily = self { return true }; return false }
    }

    var body: some View {
        ZStack {
            Group {
                switch screen {
                case .splash:
                    SplashView { goToMenu() }
                case .menu:
                    MainMenuView(
                        hasSave: hasSave,
                        dailyDone: dailyProgress.results[today] != nil,
                        streak: dailyProgress.currentStreak(today: today),
                        selectedDifficulty: $difficultyStore.value,
                        onPlay: { if hasSave { pendingStart = .classic } else { startNewGame() } },
                        onContinue: { resume(.classic) },
                        onDaily: { go(.daily) },
                        onStats: { go(.stats) },
                        onSettings: { go(.settings) },
                        onChallenges: { go(.levels) },
                        onAcademy: { go(.academy) },
                        onHowToPlay: { go(.howToPlay) }
                    )
                case .howToPlay:
                    HowToPlayView(onClose: { go(.menu) })
                case .levels:
                    ChallengesScreen(
                        progress: challengeProgress,
                        savedLevel: savedLevel,
                        onContinue: { resume(.challenge) },
                        onBack: { go(.menu) },
                        onPickLevel: { level in
                            if level == savedLevel { resume(.challenge) }
                            else if savedLevel != nil { pendingStart = .challenge(level) }
                            else { startChallenge(level) }
                        }
                    )
                case .daily:
                    DailyScreen(
                        today: today,
                        progress: dailyProgress,
                        savedDay: SaveStore.load(.daily)?.dailyKey,
                        onBack: { go(.menu) },
                        onContinue: { resume(.daily) },
                        onPlay: { if SaveStore.load(.daily) != nil { pendingStart = .daily } else { startDaily() } }
                    )
                case .stats:
                    StatsScreen(challenges: challengeProgress, daily: dailyProgress, academy: academyProgress, onBack: { go(.menu) })
                case .settings:
                    SettingsScreen(onBack: { go(.menu) })
                case .academy:
                    AcademyScreen(
                        progress: academyProgress,
                        onBack: { go(.menu) },
                        onPickLesson: { openLesson($0, returnTo: .academy) }
                    )
                case .lesson:
                    LessonDrillView(
                        lesson: lesson,
                        onBack: { go(lessonReturn) },
                        onProgress: { academyProgress = $0 }
                    )
                    .id(lesson)
                case .game:
                    GameView(
                        engine: engine,
                        onExit: {
                            leaveGame()
                            switch engine.mode {
                            case .classic: go(.menu)
                            case .challenge: go(.levels)
                            case .daily: go(.daily)
                            }
                        },
                        onNewGame: { restartCurrent() },
                        onNextChallenge: {
                            let next = (engine.challengeLevel ?? 0) + 1
                            startChallenge(next)
                        },
                        onChallengeLevels: { go(.levels) },
                        onChallengeWin: { _, _, _ in
                            // GameView already persisted via ChallengeStore; just refresh our copy.
                            challengeProgress = challengeStore.load()
                        },
                        onPractise: { leaveGame(); openLesson($0, returnTo: .game) },
                        onPractiseAfterWin: { openLesson($0, returnTo: .academy) }
                    )
                }
            }
            .disabled(pendingStart != nil)
            .accessibilityHidden(pendingStart != nil)

            if let pending = pendingStart {
                ConfirmModalView(
                    title: loc.t("confirmReplaceTitle"),
                    message: loc.t(pending.isDaily ? "confirmReplaceDailyBody" : "confirmReplaceBody"),
                    onYes: {
                        pendingStart = nil
                        switch pending {
                        case .classic: startNewGame()
                        case .challenge(let level): startChallenge(level)
                        case .daily: startDaily()
                        }
                    },
                    onCancel: { pendingStart = nil }
                )
                .accessibilityAddTraits(.isModal)
            }
        }
        .environmentObject(loc)
        .environment(\.locale, loc.locale)
        .transition(.opacity)
        .onChange(of: scenePhase) { phase in
            if phase == .active { today = DailyPuzzle.key() } // the app may wake up on another day
        }
    }

    /// Opens a screen with whatever it shows read again from storage.
    private func go(_ destination: AppScreen) {
        hasSave = SaveStore.load(.classic) != nil
        savedLevel = SaveStore.load(.challenge)?.challengeLevel
        dailyProgress = DailyStore.load()
        today = DailyPuzzle.key()
        challengeProgress = challengeStore.load()
        academyProgress = AcademyStore().load()
        withAnimation(Theme.ease) { screen = destination }
    }

    private func goToMenu() {
        withAnimation(.easeOut(duration: 0.5)) { screen = .menu }
    }

    private func startNewGame() {
        engine.reset(difficulty: difficultyStore.value)
        openGame()
    }

    private func startChallenge(_ level: Int) {
        engine.resetChallenge(level: level)
        openGame()
    }

    /// Stops the clock here rather than in GameView.onDisappear, which fires after the exit
    /// animation and could pause a game opened meanwhile.
    private func leaveGame() {
        engine.pause()
        SaveStore.save(engine)
    }

    /// Deals today's puzzle; an unfinished one is continued with `resume(.daily)` instead.
    private func startDaily() {
        today = DailyPuzzle.key()
        guard dailyProgress.results[today] == nil else { return }
        engine.resetDaily(key: today)
        openGame()
    }

    private func resume(_ mode: GameMode) {
        guard let snapshot = SaveStore.load(mode) else { return go(screen) }
        engine.restore(from: snapshot)
        openGame()
    }

    /// GameView saves as soon as it appears, replacing the previous game of the same mode.
    private func openGame() {
        withAnimation(Theme.ease) { screen = .game }
    }

    private func openLesson(_ picked: Lesson, returnTo: AppScreen) {
        lesson = picked
        lessonReturn = returnTo
        withAnimation(Theme.ease) { screen = .lesson }
    }

    private func restartCurrent() {
        if let day = engine.dailyKey {
            engine.resetDaily(key: day)
        } else if let level = engine.challengeLevel {
            engine.resetChallenge(level: level)
        } else {
            engine.reset(difficulty: engine.difficulty)
        }
        SaveStore.save(engine)
    }
}
