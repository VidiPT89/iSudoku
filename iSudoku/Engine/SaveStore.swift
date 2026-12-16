import Foundation

/// Persists one in-progress game per mode, so a challenge or the daily puzzle never replaces the
/// game behind "Continue" on the main menu.
enum SaveStore {
    /// The classic key predates the other modes: version 1.0 also kept challenges there.
    private static func key(_ mode: GameMode) -> String {
        mode == .classic ? "isudoku-save" : "isudoku-save-\(mode.rawValue)"
    }

    static func save(_ engine: GameEngine) {
        guard !engine.isWon else { clear(engine.mode); return }
        write(engine.makeSnapshot())
    }

    private static func write(_ snapshot: SudokuSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        UserDefaults.standard.set(data, forKey: key(snapshot.mode))
    }

    static func load(_ mode: GameMode) -> SudokuSnapshot? {
        guard let data = UserDefaults.standard.data(forKey: key(mode)) else { return nil }
        guard let snapshot = try? JSONDecoder().decode(SudokuSnapshot.self, from: data),
              snapshot.mode == mode, snapshot.isValid, snapshot.values != snapshot.solution else { clear(mode); return nil }
        return snapshot
    }

    static func clear(_ mode: GameMode) {
        UserDefaults.standard.removeObject(forKey: key(mode))
    }

    /// Moves a challenge saved by version 1.0 out of the classic slot. Call once at launch.
    static func migrate() {
        guard let data = UserDefaults.standard.data(forKey: key(.classic)),
              let snapshot = try? JSONDecoder().decode(SudokuSnapshot.self, from: data),
              snapshot.mode == .challenge else { return }
        if load(.challenge) == nil { write(snapshot) }
        clear(.classic)
    }
}
