import Foundation

/// Local, backend-free leaderboard: best (lowest) elapsed time and best (fewest) hints used,
/// tracked independently per difficulty. Persisted with UserDefaults + Codable, following the
/// exact same pattern as SaveStore (see SaveStore.swift) rather than introducing a new
/// persistence mechanism.
struct LeaderboardEntry: Codable, Equatable {
    var bestTimeSeconds: Double?
    var bestHints: Int?
    /// Counted since version 1.1; nil in records saved before it.
    var wins: Int?
    var totalSeconds: Double?

    var averageSeconds: Double? {
        guard let wins, wins > 0, let totalSeconds else { return nil }
        return totalSeconds / Double(wins)
    }
}

enum Leaderboard {
    private static let key = "isudoku-leaderboard"

    static func loadAll() -> [String: LeaderboardEntry] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([String: LeaderboardEntry].self, from: data)
        else { return [:] }
        return decoded.mapValues { entry in
            LeaderboardEntry(
                bestTimeSeconds: entry.bestTimeSeconds.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil },
                bestHints: entry.bestHints.flatMap { $0 >= 0 ? $0 : nil },
                wins: entry.wins.flatMap { (0..<1_000_000_000).contains($0) ? $0 : nil },
                totalSeconds: entry.totalSeconds.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
            )
        }
    }

    private static func saveAll(_ entries: [String: LeaderboardEntry]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    /// Records a completed game, keeping whichever of the previous best / new result is better
    /// for each metric independently (a win can improve the time record, the hints record, both,
    /// or neither). Returns the entry after the update plus whether each metric was a new record,
    /// for UI ("New Best!" badges).
    @discardableResult
    static func recordCompletion(difficulty: Difficulty, timeSeconds: Double, hintsUsed: Int) -> (entry: LeaderboardEntry, newBestTime: Bool, newBestHints: Bool) {
        var all = loadAll()
        var current = all[difficulty.rawValue] ?? LeaderboardEntry()

        var newBestTime = false
        if current.bestTimeSeconds == nil || timeSeconds < current.bestTimeSeconds! {
            current.bestTimeSeconds = timeSeconds
            newBestTime = true
        }

        var newBestHints = false
        if current.bestHints == nil || hintsUsed < current.bestHints! {
            current.bestHints = hintsUsed
            newBestHints = true
        }

        current.wins = (current.wins ?? 0) + 1
        current.totalSeconds = (current.totalSeconds ?? 0) + timeSeconds

        all[difficulty.rawValue] = current
        saveAll(all)
        return (current, newBestTime, newBestHints)
    }
}
