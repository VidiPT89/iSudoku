import Foundation

@main
enum EngineTests {
    static var checks = 0
    static func check(_ condition: @autoclosure () -> Bool, _ message: String, line: Int = #line) {
        checks += 1
        if condition() { return }
        print("FAILED, line \(line): \(message)") // -O strips precondition messages
        exit(1)
    }
    static func main() {
        let engine = GameEngine()
        let original = engine.makeSnapshot()
        check(original.isValid, "fresh snapshot")
        check(SudokuSolver.countSolutions(Array(repeating: 1, count: 81)) == 0, "conflicting full board")
        check(SudokuSolver.countSolutions([1, 2]) == 0, "short board")
        check(SudokuSolver.countSolutions(original.solution, cap: 0) == 0, "zero cap")
        check(SudokuSolver.countSolutions(original.solution) == 1, "solved board")
        check(SudokuSolver.countSolutions(Array(repeating: 0, count: 81)) == 2, "multiple solutions")
        check(SudokuSolver.countSolutions(Array(repeating: 0, count: 81), cap: 5) == 5, "cap respected")
        let inkala = "800000000003600000070090200050007000000045700000100030001000068008500010090000400".compactMap { $0.wholeNumberValue }
        check(SudokuSolver.countSolutions(inkala) == 1, "known minimal puzzle is unique")
        let corruptions: [(inout SudokuSnapshot) -> Void] = [
            { $0.values = [] }, { $0.solution = Array(repeating: 1, count: 81) },
            { $0.given[0] = 2 }, { $0.selectedIndex = 81 }, { $0.notes[0] = [10] },
            { $0.difficulty = "unknown" }, { $0.elapsedSeconds = -1 },
            { $0.elapsedSeconds = .infinity }, { $0.hintsUsed = 99 }, { $0.challengeLevel = 0 }
        ]
        for corrupt in corruptions {
            var invalid = original
            corrupt(&invalid)
            check(!invalid.isValid, "corrupt snapshot rejected")
            check(!engine.restore(from: invalid), "restore leaves live game intact")
            check(engine.makeSnapshot().values == original.values, "board preserved")
        }
        let target = original.values.firstIndex(of: 0)!
        engine.selectCell(target)
        engine.enterDigit(original.solution[target])
        check(engine.canUndo, "first move enables undo")
        engine.toggleNotesMode()
        check(engine.enterDigit(2) == .ignored, "no hidden notes on filled cells")
        engine.undo()
        check(engine.cells[target].value == nil, "undo clears entry")
        engine.enterDigit(2)
        engine.enterDigit(3)
        check(engine.cells[target].notes == [2, 3], "pencil marks")
        engine.undo()
        check(engine.cells[target].notes == [2], "undo notes")
        engine.toggleNotesMode()
        engine.hint()
        check(engine.hintsUsed == 1, "hint budget")
        engine.undo()
        check(engine.hintsUsed == 1 && engine.cells[target].notes == [2], "hint undo keeps cost and restores notes")
        var timed = original
        timed.elapsedSeconds = 123
        check(engine.restore(from: timed), "valid restore")
        engine.pause()
        let paused = engine.elapsedSeconds
        Thread.sleep(forTimeInterval: 0.02)
        check(engine.elapsedSeconds == paused, "pause freezes clock")
        engine.resume()
        Thread.sleep(forTimeInterval: 0.02)
        check(engine.elapsedSeconds > paused, "resume restarts clock")
        for difficulty in Difficulty.allCases {
            for _ in 0..<5 {
                let puzzle = SudokuGenerator.generate(difficulty)
                check(SudokuSolver.countSolutions(puzzle.given) == 1, "unique \(difficulty)")
                check(puzzle.given.enumerated().allSatisfy { $0.element == 0 || $0.element == puzzle.solution[$0.offset] }, "givens match")
                let clues = puzzle.given.filter { $0 != 0 }.count
                check(clues >= difficulty.minClues && clues <= difficulty.minClues + 3, "clue count near target \(difficulty): \(clues)")
            }
        }
        engine.resetChallenge(level: 100)
        check(engine.makeSnapshot().isValid, "expert save")
        var almostWon = original
        almostWon.values = original.solution
        almostWon.values[target] = 0
        engine.restore(from: almostWon)
        engine.selectCell(target)
        check(engine.enterDigit(original.solution[target]) == .won, "last digit wins")
        let finished = engine.elapsedSeconds
        Thread.sleep(forTimeInterval: 0.02)
        check(engine.elapsedSeconds == finished, "victory freezes time")
        let digit = original.solution[0]
        let alternate = digit % 9 + 1
        var blank = original
        blank.given = Array(repeating: 0, count: 81)
        blank.values = Array(repeating: 0, count: 81)
        blank.notes = Array(repeating: [], count: 81)
        blank.notes[1] = [digit, alternate]
        for i in [9, 10, 40] { blank.notes[i] = [digit] }
        blank.undoStack = []
        engine.restore(from: blank)
        engine.selectCell(0)
        engine.enterDigit(digit)
        check(!engine.cells[1].notes.contains(digit), "row note cleared")
        check(engine.cells[1].notes.contains(alternate), "other candidate retained")
        check(!engine.cells[9].notes.contains(digit), "column note cleared")
        check(!engine.cells[10].notes.contains(digit), "box note cleared")
        check(engine.cells[40].notes.contains(digit), "unrelated note retained")
        let data = try! JSONEncoder().encode(engine.makeSnapshot())
        let saved = try! JSONDecoder().decode(SudokuSnapshot.self, from: data)
        check(engine.restore(from: saved) && engine.canUndo, "undo history survives JSON roundtrip")
        engine.undo()
        check(engine.cells[0].value == nil, "restored undo restores digit")
        check([1,9,10,40].allSatisfy { engine.cells[$0].notes.contains(digit) }, "restored undo restores peer notes")
        check(!engine.canUndo, "history consumed")
        for _ in 0..<engine.maxHints { engine.hint(); engine.undo() }
        check(engine.hintsUsed == engine.maxHints, "undo cannot refund hints")
        check(engine.hint() == .hintExhausted, "hint budget cannot be bypassed")
        let badEntries = [
            UndoEntry(index: 81, prevValue: nil, prevNotes: [], peerNotes: []),
            UndoEntry(index: 0, prevValue: 10, prevNotes: [], peerNotes: []),
            UndoEntry(index: 0, prevValue: nil, prevNotes: [0], peerNotes: []),
            UndoEntry(index: 0, prevValue: nil, prevNotes: [], peerNotes: [NoteBackup(index: 40, notes: [digit])])
        ]
        for bad in badEntries {
            var invalid = blank
            invalid.undoStack = [bad]
            check(!invalid.isValid, "invalid history rejected")
        }
        var legacy = blank
        legacy.undoStack = nil
        check(engine.restore(from: legacy) && !engine.canUndo, "legacy saves still load")
        engine.selectCell(0)
        engine.toggleNotesMode()
        for _ in 0..<205 { engine.enterDigit(1) }
        check(engine.makeSnapshot().undoStack?.count == 200, "history bounded")
        let boundedData = try! JSONEncoder().encode(engine.makeSnapshot())
        engine.restore(from: try! JSONDecoder().decode(SudokuSnapshot.self, from: boundedData))
        for _ in 0..<200 { engine.undo() }
        check(!engine.canUndo && engine.cells[0].notes.contains(1), "bounded history roundtrip")
        var solved = blank
        solved.values = original.solution
        engine.restore(from: solved)
        engine.selectCell(0)
        check(engine.enterDigit(alternate) == .ignored, "won game is immutable")
        check(engine.clearCell() == .ignored, "cannot clear won board")
        check(engine.undo() == .ignored, "cannot undo a recorded win")
        check(engine.hint() == .ignored, "cannot spend hint after win")
        // Pedagogical hints: deductions only, wrong entries first, explanation is transient.
        check(!Techniques.solvesLogically(inkala), "inkala needs more than singles")
        for difficulty in [Difficulty.easy, .medium] {
            for _ in 0..<5 {
                let puzzle = SudokuGenerator.generate(difficulty)
                check(Techniques.solvesLogically(puzzle.given), "\(difficulty) solvable with singles")
                if let step = Techniques.findSingle(in: Techniques.candidateMasks(puzzle.given)) {
                    check(puzzle.solution[step.index] == step.digit, "single matches solution")
                } else { check(false, "single exists") }
            }
        }
        check(SudokuUnit(kind: .box, index: 4).cells == [30, 31, 32, 39, 40, 41, 48, 49, 50], "box indices")
        let teacher = GameEngine()
        teacher.clue()
        check(teacher.hintsUsed == 0 && teacher.lastHint?.revealed == false, "clue is free and fills nothing")
        let cluedIndex = teacher.lastHint?.index
        teacher.hint()
        check(teacher.lastHint?.revealed == true && teacher.lastHint?.index == cluedIndex, "reveal fills the clued cell")
        check([HintTechnique.hidden, .naked].contains(teacher.lastHint?.technique), "fresh easy hint is a deduction")
        if let hint = teacher.lastHint {
            let text = Localization.shared.hintExplanation(hint)
            check(text.contains("\(hint.digit)") && !text.contains("{"), "hint explanation filled")
        }
        let blankCell = teacher.cells.firstIndex { $0.value == nil }!
        teacher.selectCell(blankCell)
        let answer = teacher.makeSnapshot().solution[blankCell]
        teacher.enterDigit(answer % 9 + 1)
        check(teacher.lastHint == nil, "a move clears the explanation")
        teacher.hint()
        check(teacher.lastHint?.technique == .wrong && teacher.lastHint?.index == blankCell, "wrong entry fixed first")
        teacher.undo()
        check(teacher.lastHint == nil, "undo clears the explanation")
        check(Techniques.findSingle(in: Techniques.candidateMasks(Array(repeating: 0, count: 81))) == nil, "no single on empty grid")
        // Elimination techniques on hand-made candidate grids.
        var pointing = Array(repeating: 0, count: 81)
        pointing[0] = 1 << 5; pointing[1] = 1 << 5; pointing[5] = (1 << 5) | (1 << 3)
        let pointed = Techniques.findElimination(pointing)
        check(pointed?.kind == .pointing && pointed?.removals == [Elimination.Removal(index: 5, bits: 32)], "pointing")
        var pairGrid = Array(repeating: 0, count: 81)
        pairGrid[0] = (1 << 2) | (1 << 7); pairGrid[1] = pairGrid[0]; pairGrid[2] = (1 << 2) | (1 << 4)
        let paired = Techniques.findElimination(pairGrid)
        check(paired?.kind == .pair && paired?.digits == [2, 7] && paired?.removals == [Elimination.Removal(index: 2, bits: 4)], "naked pair")
        check(Techniques.findElimination(Array(repeating: 0, count: 81)) == nil, "no elimination on empty candidates")
        var xWingGrid = Array(repeating: 0, count: 81)
        for i in [1, 6, 37, 42] { xWingGrid[i] = 1 << 3 }
        xWingGrid[64] = (1 << 3) | (1 << 5)
        let xWing = Techniques.findElimination(xWingGrid)
        check(xWing?.kind == .xWing && xWing?.base == [0, 4] && xWing?.cover == [1, 6] && xWing?.removals == [Elimination.Removal(index: 64, bits: 8)], "x-wing")
        check(Techniques.findElimination(xWingGrid, level: .basic) == nil, "x-wing is beyond the basic level")
        Localization.shared.choice = .en
        let xWingHint = HintPlan(index: 64, digit: 5, technique: .naked, unit: nil, eliminations: [xWing!], highlight: [], revealed: true)
        check(Localization.shared.hintExplanation(xWingHint) == "X-Wing: in rows 1 and 5, 3 can only go in columns 2 and 7, so it leaves the other cells of those columns.\nRow 8, column 2: only 5 is left. Every other candidate of that cell has been ruled out.", "x-wing text")
        for _ in 0..<3 {
            let expert = SudokuGenerator.generate(.expert, targetClues: 23)
            check(Techniques.solvesLogically(expert.given, level: .advanced), "expert solvable by logic")
        }
        let pointingHint = HintPlan(index: 0, digit: 9, technique: .naked, unit: nil, eliminations: [pointed!], highlight: [])
        Localization.shared.choice = .en
        check(Localization.shared.hintExplanation(pointingHint) == "In box 1, 5 can only go in row 1, so it leaves the rest of row 1.\nRow 1 has a cell where only one digit fits.\nPress Reveal to fill the cell in (uses a hint).", "clue text with elimination")
        for _ in 0..<5 {
            let hard = SudokuGenerator.generate(.hard)
            check(Techniques.solvesLogically(hard.given, level: .basic) && !Techniques.solvesLogically(hard.given), "hard needs eliminations, never guessing")
        }
        for _ in 0..<3 {
            let hard = SudokuGenerator.generate(.hard)
            var work = hard.given, sound = true, longest = 0
            while let plan = Techniques.planDeduction(work) {
                longest = max(longest, plan.eliminations.count)
                if hard.solution[plan.single.index] != plan.single.digit { sound = false }
                work[plan.single.index] = plan.single.digit
                if !work.contains(0) { break }
            }
            check(sound && !work.contains(0) && longest <= 30, "hint deductions are sound and finish hard puzzles")
        }
        advancedTechniques()
        autoNotes(blank: blank, digit: digit)
        daily()
        saveSlots()
        statistics()
        localization()
        UserDefaults.standard.removeObject(forKey: SoundManager.enabledKey)
        check(SoundManager.isEnabled, "sound defaults on")
        print("EngineTests.swift: \(checks) checks passed")
    }

    /// Each technique on a hand-made candidate grid, then every elimination on real boards.
    static func advancedTechniques() {
        func mask(_ digits: Int...) -> Int { digits.reduce(0) { $0 | (1 << $1) } }
        func first(_ masks: [Int], _ kind: Elimination.Kind) -> Elimination? {
            var found: Elimination?
            Techniques.forEachElimination(masks) { if $0.kind == kind { found = $0; return true }; return false }
            return found
        }
        var hidden = Array(repeating: 0, count: 81)
        hidden[0] = mask(1, 2, 5); hidden[4] = mask(1, 2, 6)
        for i in [1, 2, 3, 5] { hidden[i] = mask(5, 6) }
        let hiddenPair = first(hidden, .hiddenPair)
        check(hiddenPair?.digits == [1, 2] && hiddenPair?.cells == [0, 4], "hidden pair")
        check(hiddenPair?.removals == [.init(index: 0, bits: mask(5)), .init(index: 4, bits: mask(6))], "hidden pair removals")

        var triple = Array(repeating: 0, count: 81)
        triple[0] = mask(1, 2); triple[3] = mask(2, 3); triple[6] = mask(1, 3); triple[8] = mask(1, 9)
        let nakedTriple = first(triple, .triple)
        check(nakedTriple?.cells == [0, 3, 6] && nakedTriple?.removals == [.init(index: 8, bits: mask(1))], "naked triple")

        var wing = Array(repeating: 0, count: 81)
        wing[0] = mask(1, 2); wing[4] = mask(1, 3); wing[36] = mask(2, 3); wing[40] = mask(3, 8)
        let xyWing = first(wing, .xyWing)
        check(xyWing?.digits == [1, 2, 3] && xyWing?.cells == [0, 4, 36] && xyWing?.removals == [.init(index: 40, bits: mask(3))], "xy-wing")

        var fish = Array(repeating: 0, count: 81)
        for i in [0, 3, 30, 33, 54, 60] { fish[i] = mask(4) } // rows 1, 4 and 7
        fish[72] = mask(4, 5)
        let swordfish = first(fish, .swordfish)
        check(swordfish?.base == [0, 3, 6] && swordfish?.cover == [0, 3, 6] && swordfish?.removals == [.init(index: 72, bits: mask(4))], "swordfish")
        check(Techniques.findElimination(fish, level: .basic)?.kind != .swordfish, "swordfish is beyond the basic level")

        for language in [Lang.pt, .en] {
            Localization.shared.choice = language
            for e in [hiddenPair!, nakedTriple!, xyWing!, swordfish!] {
                check(!Localization.shared.eliminationText(e).contains("{"), "\(e.kind) text filled in \(language)")
            }
        }

        // Soundness: no technique may ever remove a digit of the solution, and the hints alone
        // finish every expert puzzle with correct digits.
        var kinds: Set<String> = []
        for _ in 0..<25 {
            let expert = SudokuGenerator.generate(.expert)
            var work = expert.given, sound = true
            while work.contains(0) {
                Techniques.forEachElimination(Techniques.candidateMasks(work)) { e in
                    kinds.insert("\(e.kind)")
                    if e.removals.contains(where: { $0.bits & (1 << expert.solution[$0.index]) != 0 }) { sound = false }
                    return false
                }
                guard let plan = Techniques.planDeduction(work) else { break }
                if expert.solution[plan.single.index] != plan.single.digit { sound = false }
                work[plan.single.index] = plan.single.digit
            }
            check(sound, "eliminations never touch the solution")
            check(work == expert.solution, "hints finish expert puzzles")
        }
        // With an empty cell selected that has no deduction yet, the hint points at another cell.
        let guide = GameEngine()
        for _ in 0..<5 {
            guide.reset(difficulty: .expert)
            for i in 0..<81 where guide.cells[i].value == nil {
                guide.selectCell(i)
                let plan = guide.planHint()
                check(plan != nil && plan?.technique != .reveal, "a solvable board always gets an explained hint")
                check(plan?.digit == guide.makeSnapshot().solution[plan!.index], "and it is correct")
            }
        }
        check(kinds.count == 8, "every technique seen on real boards: \(kinds.sorted())")
    }

    static func autoNotes(blank: SudokuSnapshot, digit: Int) {
        let engine = GameEngine()
        let start = engine.makeSnapshot()
        check(engine.fillNotes() == .notesFilled, "notes filled")
        let masks = Techniques.candidateMasks(start.values)
        check((0..<81).allSatisfy { engine.cells[$0].notes == Set(Techniques.digits(of: masks[$0])) }, "every candidate written")
        check((0..<81).allSatisfy { start.values[$0] != 0 || engine.cells[$0].notes.contains(start.solution[$0]) }, "the answer is always among the notes")
        check(engine.fillNotes() == .ignored, "nothing left to fill")
        check(engine.wrongMoves == 0 && engine.hintsUsed == 0, "filling notes costs no stars")
        let data = try! JSONEncoder().encode(engine.makeSnapshot())
        check(engine.restore(from: try! JSONDecoder().decode(SudokuSnapshot.self, from: data)), "filled notes survive a save")
        engine.undo()
        check(engine.cells.allSatisfy { $0.notes.isEmpty }, "one undo restores all the notes")
        var invalid = blank
        invalid.undoStack = [UndoEntry(index: 0, prevValue: nil, prevNotes: [], peerNotes: [], filledNotes: [NoteBackup(index: 81, notes: [])])]
        check(!invalid.isValid, "invalid filled notes rejected")
    }

    static func daily() {
        check(DailyPuzzle.dayNumber(key: "1970-01-01") == 0, "epoch")
        check(DailyPuzzle.weekday(dayNumber: 0) == 3, "1970-01-01 was a Thursday")
        for bad in ["", "2026-13-01", "2026-02-29", "2026-2-3", "abcd-ef-gh", "2026-12-16x"] {
            check(DailyPuzzle.dayNumber(key: bad) == nil, "bad key \(bad)")
        }
        check(DailyPuzzle.key(dayNumber: DailyPuzzle.dayNumber(key: "2028-02-29")!) == "2028-02-29", "key roundtrip")
        let lateInLisbon = Date(timeIntervalSince1970: 1_797_463_800) // 2026-12-16 23:30 UTC
        check(DailyPuzzle.key(for: lateInLisbon, timeZone: TimeZone(identifier: "Europe/Lisbon")!) == "2026-12-16", "local day")
        check(DailyPuzzle.key(for: lateInLisbon, timeZone: TimeZone(identifier: "Asia/Tokyo")!) == "2026-12-17", "local day in Tokyo")
        // 2026-12-14 is a Monday.
        let week = (14...20).map { DailyPuzzle.difficulty(key: "2026-12-\($0)")! }
        check(week == [.easy, .medium, .medium, .hard, .hard, .expert, .expert], "week ramps up")
        var boards: Set<[Int]> = []
        for day in 14...20 {
            let key = "2026-12-\(day)"
            let a = DailyPuzzle.generate(key: key)!, b = DailyPuzzle.generate(key: key)!
            check(a.given == b.given && a.solution == b.solution, "same board for everyone on \(key)")
            check(SudokuSolver.countSolutions(a.given) == 1, "daily is unique")
            boards.insert(a.given)
        }
        check(boards.count == 7, "a new board each day")
        // Pinned: if this changes, people on different versions get different daily puzzles.
        let pinned = DailyPuzzle.generate(key: "2026-12-14")!.given.map(String.init).joined()
        check(pinned == "407130002001902000039460000300500080974013206805276040020301560500680100000720400", "daily board changed: \(pinned)")

        var progress = DailyProgress()
        let result = DailyResult(timeSeconds: 60, hintsUsed: 1)
        check(progress.currentStreak(today: "2026-12-16") == 0 && progress.bestStreak == 0, "no streak yet")
        for key in ["2026-12-10", "2026-12-11", "2026-12-12", "2026-12-14", "2026-12-15"] { progress.record(key: key, result: result) }
        check(progress.currentStreak(today: "2026-12-16") == 2, "today still open keeps the streak")
        check(progress.currentStreak(today: "2026-12-17") == 0, "a missed day ends it")
        check(progress.bestStreak == 3, "best streak")
        progress.record(key: "2026-12-16", result: result)
        progress.record(key: "2026-12-16", result: DailyResult(timeSeconds: 1, hintsUsed: 0))
        check(progress.currentStreak(today: "2026-12-16") == 3 && progress.results["2026-12-16"] == result, "first result of the day is kept")
        progress.record(key: "nonsense", result: result)
        check(progress.results.count == 6, "bad keys ignored")

        let engine = GameEngine()
        engine.resetDaily(key: "2026-12-14")
        check(engine.mode == .daily && engine.makeSnapshot().isValid, "daily save is valid")
        var mismatched = engine.makeSnapshot()
        mismatched.dailyKey = "2026-12-20"
        check(!mismatched.isValid, "daily difficulty must match its day")
    }

    static func saveSlots() {
        for mode in GameMode.allCases { SaveStore.clear(mode) }
        let engine = GameEngine()
        engine.reset(difficulty: .expert)
        let classic = engine.makeSnapshot()
        SaveStore.save(engine)
        engine.resetChallenge(level: 3)
        SaveStore.save(engine)
        engine.resetDaily(key: "2026-12-16")
        SaveStore.save(engine)
        check(SaveStore.load(.classic)?.values == classic.values, "a challenge keeps the classic game")
        check(SaveStore.load(.challenge)?.challengeLevel == 3, "challenge slot")
        check(SaveStore.load(.daily)?.dailyKey == "2026-12-16", "daily slot")
        // Version 1.0 kept challenges in the classic slot.
        for mode in GameMode.allCases { SaveStore.clear(mode) }
        engine.resetChallenge(level: 5)
        UserDefaults.standard.set(try! JSONEncoder().encode(engine.makeSnapshot()), forKey: "isudoku-save")
        SaveStore.migrate()
        check(SaveStore.load(.classic) == nil && SaveStore.load(.challenge)?.challengeLevel == 5, "old challenge save migrated")
        for mode in GameMode.allCases { SaveStore.clear(mode) }
    }

    static func statistics() {
        let key = "isudoku-leaderboard"
        UserDefaults.standard.set(Data("{\"easy\":{\"bestTimeSeconds\":100,\"bestHints\":1}}".utf8), forKey: key)
        check(Leaderboard.loadAll()["easy"]?.bestTimeSeconds == 100, "records from 1.0 still load")
        Leaderboard.recordCompletion(difficulty: .easy, timeSeconds: 200, hintsUsed: 2)
        Leaderboard.recordCompletion(difficulty: .easy, timeSeconds: 80, hintsUsed: 3)
        let entry = Leaderboard.loadAll()["easy"]!
        check(entry == LeaderboardEntry(bestTimeSeconds: 80, bestHints: 1, wins: 2, totalSeconds: 280) && entry.averageSeconds == 140, "wins and average")
        UserDefaults.standard.removeObject(forKey: key)
    }

    static func localization() {
        check(Localization.deviceLanguage(["pt-BR", "en"]) == .pt && Localization.deviceLanguage(["pt-PT"]) == .pt, "portuguese devices")
        check(Localization.deviceLanguage(["en-US", "pt-PT"]) == .en && Localization.deviceLanguage(["fr-FR"]) == .en && Localization.deviceLanguage([]) == .en, "everyone else gets english")
        Localization.shared.choice = .pt
        check(Localization.shared.lang == .pt, "explicit choice wins")
        Localization.shared.choice = nil
        check(Localization.shared.lang == Localization.deviceLanguage(), "automatic follows the device")
        func placeholders(_ s: String) -> Set<String> {
            Set(s.split(separator: "{", omittingEmptySubsequences: false).dropFirst().compactMap { $0.split(separator: "}").first.map(String.init) })
        }
        for table in [Localization.shared.strings, academyStrings] {
            check(Set(table[.pt]!.keys) == Set(table[.en]!.keys), "same keys in both languages")
            for (key, text) in table[.pt]! { check(placeholders(text) == placeholders(table[.en]![key]!), "placeholders of \(key)") }
            check(table.values.allSatisfy { $0.values.allSatisfy { !$0.contains("\u{2014}") } }, "no em dashes")
        }
    }
}
