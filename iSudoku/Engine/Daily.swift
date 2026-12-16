import Foundation

/// The puzzle of the day: the date is the seed, so everyone gets the same board without a server.
/// Days are written "2026-12-16" in the player's own time zone and always in the Gregorian calendar.
enum DailyPuzzle {
    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    static func key(for date: Date = Date(), timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    /// Days since 1970-01-01, or nil if the key is not a real date.
    static func dayNumber(key: String) -> Int? {
        let parts = key.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
        guard key.count == 10, parts.count == 3, let y = parts[0], let m = parts[1], let d = parts[2],
              let date = utc.date(from: DateComponents(year: y, month: m, day: d)),
              self.key(for: date, timeZone: utc.timeZone) == key else { return nil }
        return Int((date.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    static func key(dayNumber: Int) -> String {
        key(for: Date(timeIntervalSince1970: Double(dayNumber) * 86_400), timeZone: utc.timeZone)
    }

    /// 0 = Monday ... 6 = Sunday.
    static func weekday(dayNumber: Int) -> Int { ((dayNumber + 3) % 7 + 7) % 7 }

    /// The week gets harder as it goes: easy on Monday, expert at the weekend.
    static func difficulty(key: String) -> Difficulty? {
        guard let day = dayNumber(key: key) else { return nil }
        switch weekday(dayNumber: day) {
        case 0: return .easy
        case 1, 2: return .medium
        case 3, 4: return .hard
        default: return .expert
        }
    }

    static func generate(key: String) -> GeneratedPuzzle? {
        guard let day = dayNumber(key: key), let difficulty = difficulty(key: key) else { return nil }
        var rng = SeededGenerator(seed: UInt64(bitPattern: Int64(day)))
        return SudokuGenerator.generate(difficulty, using: &rng)
    }
}

struct DailyResult: Codable, Equatable {
    var timeSeconds: Double
    var hintsUsed: Int
}

/// Finished daily puzzles by day, from which the streaks are worked out.
struct DailyProgress: Codable, Equatable {
    var results: [String: DailyResult] = [:]

    private var days: Set<Int> { Set(results.keys.compactMap(DailyPuzzle.dayNumber)) }

    /// Days in a row up to today; a day not played yet does not break the streak until it ends.
    func currentStreak(today: String) -> Int {
        guard let today = DailyPuzzle.dayNumber(key: today) else { return 0 }
        let days = self.days
        var day = days.contains(today) ? today : today - 1
        var count = 0
        while days.contains(day) { count += 1; day -= 1 }
        return count
    }

    var bestStreak: Int {
        let days = self.days
        return days.filter { !days.contains($0 - 1) }.map { start in
            var day = start
            while days.contains(day + 1) { day += 1 }
            return day - start + 1
        }.max() ?? 0
    }

    /// Keeps the first result of each day.
    mutating func record(key: String, result: DailyResult) {
        guard DailyPuzzle.dayNumber(key: key) != nil, results[key] == nil else { return }
        results[key] = result
    }
}

enum DailyStore {
    private static let key = "isudoku-daily"

    static func load() -> DailyProgress {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode(DailyProgress.self, from: data) else { return DailyProgress() }
        return DailyProgress(results: decoded.results.filter {
            DailyPuzzle.dayNumber(key: $0.key) != nil && $0.value.timeSeconds.isFinite && $0.value.timeSeconds >= 0 && $0.value.hintsUsed >= 0
        })
    }

    @discardableResult
    static func recordWin(key day: String, timeSeconds: Double, hintsUsed: Int) -> DailyProgress {
        var progress = load()
        progress.record(key: day, result: DailyResult(timeSeconds: timeSeconds, hintsUsed: hintsUsed))
        if let data = try? JSONEncoder().encode(progress) { UserDefaults.standard.set(data, forKey: key) }
        return progress
    }
}
