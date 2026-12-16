import Foundation

struct GeneratedPuzzle {
    let given: [Int]
    let solution: [Int]
}

/// SplitMix64: a tiny seeded generator, so the daily puzzle is the same on every device.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum SudokuGenerator {
    /// Fisher-Yates written out rather than `shuffled(using:)`, whose algorithm the standard
    /// library may change: a seed has to keep producing the same puzzle.
    private static func shuffled<R: RandomNumberGenerator>(_ range: some Sequence<Int>, using rng: inout R) -> [Int] {
        var items = Array(range)
        for i in stride(from: items.count - 1, to: 0, by: -1) {
            items.swapAt(i, Int(rng.next() % UInt64(i + 1)))
        }
        return items
    }

    /// Fills an empty 9x9 grid via randomized backtracking. Shuffling the digit order at
    /// each cell (rather than always trying 1-9 in order) means a fresh full grid every
    /// call, which is what makes each generated puzzle different.
    private static func fillGrid<R: RandomNumberGenerator>(_ grid: inout [Int], using rng: inout R) -> Bool {
        guard let idx = grid.firstIndex(of: 0) else { return true }
        let row = idx / 9, col = idx % 9
        for digit in shuffled(1...9, using: &rng) {
            if SudokuSolver.isLegal(grid, row, col, digit) {
                grid[idx] = digit
                if fillGrid(&grid, using: &rng) { return true }
                grid[idx] = 0
            }
        }
        return false
    }

    /// Puzzles are graded by the human techniques they need, so they never require guessing:
    /// `singlesOnlyMinClues`+ clues (Easy, Medium and matching challenge levels) — singles only;
    /// `techniquesMinClues`+ (Hard and matching levels) — plus pointing, claiming and naked pairs;
    /// below that (Expert and expert challenge levels) — plus hidden pairs, naked triples, X-Wing,
    /// XY-Wing and Swordfish.
    static let singlesOnlyMinClues = 32
    static let techniquesMinClues = 26

    /// Technique band for a clue target: the hardest technique allowed and the dig budget spent
    /// looking for a puzzle that really needs it. Those are uncommon below 26 clues, so after `settleAfter` attempts an expert search accepts one that needs the basic
    /// eliminations, which almost every expert level reaches.
    private static func band(for floor: Int) -> (level: TechniqueLevel, attempts: Int, settleAfter: Int) {
        if floor >= singlesOnlyMinClues { return (.singles, 12, 12) }
        if floor >= techniquesMinClues { return (.basic, 40, 40) }
        return (.advanced, 60, 20)
    }

    /// A single dig can get stuck above the target on low clue counts, so `generate` retries and
    /// keeps the best puzzle: first one that reaches the target, then one the simpler technique
    /// levels cannot finish, so Hard asks for eliminations and expert levels for an advanced
    /// technique when one turns up.
    static func generate(_ difficulty: Difficulty, targetClues: Int? = nil) -> GeneratedPuzzle {
        var rng = SystemRandomNumberGenerator()
        return generate(difficulty, targetClues: targetClues, using: &rng)
    }

    static func generate<R: RandomNumberGenerator>(_ difficulty: Difficulty, targetClues: Int? = nil, using rng: inout R) -> GeneratedPuzzle {
        let floor = targetClues ?? difficulty.minClues
        let (level, attempts, settleAfter) = band(for: floor)
        // Lower is better: reaching the target matters most, then each simpler level that still
        // finishes the puzzle costs a point.
        func score(_ dug: (puzzle: GeneratedPuzzle, clues: Int)) -> Int {
            var points = dug.clues > floor ? level.rawValue + 1 : 0
            for simpler in 0..<level.rawValue where Techniques.solvesLogically(dug.puzzle.given, level: TechniqueLevel(rawValue: simpler)!) { points += 1 }
            return points
        }
        var best = digOnce(towards: floor, level: level, using: &rng)
        var bestScore = score(best)
        var attempt = 1
        while attempt < attempts && bestScore > 0 && !(attempt >= settleAfter && bestScore <= 1) {
            let dug = digOnce(towards: floor, level: level, using: &rng)
            let dugScore = score(dug)
            if dugScore < bestScore || (dugScore == bestScore && dug.clues < best.clues) { best = dug; bestScore = dugScore }
            attempt += 1
        }
        return best.puzzle
    }

    private static func digOnce<R: RandomNumberGenerator>(towards floor: Int, level: TechniqueLevel, using rng: inout R) -> (puzzle: GeneratedPuzzle, clues: Int) {
        var full = [Int](repeating: 0, count: 81)
        _ = fillGrid(&full, using: &rng)
        let solution = full

        var puzzle = full
        var clues = 81
        let order = shuffled(0..<81, using: &rng)
        for idx in order {
            if clues <= floor { break }
            let backup = puzzle[idx]
            puzzle[idx] = 0
            if Techniques.solvesLogically(puzzle, level: level) {
                clues -= 1
            } else {
                puzzle[idx] = backup
            }
        }

        return (GeneratedPuzzle(given: puzzle, solution: solution), clues)
    }
}
