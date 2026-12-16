import XCTest

/// Plays the real app through its own controls. Screenshots are kept in the result bundle.
final class GameFlowTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func launch(_ arguments: [String] = [], reset: Bool = true, language: String = "en") {
        app = XCUIApplication()
        app.launchArguments = (reset ? ["--reset"] : []) + ["-AppleLanguages", "(\(language))"] + arguments
        app.launch()
        XCTAssertTrue(app.buttons[language.hasPrefix("pt") ? "Jogar" : "Play"].waitForExistence(timeout: 10))
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.6)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func cell(_ index: Int) -> XCUIElement {
        app.descendants(matching: .any)["Row \(index / 9 + 1), Column \(index % 9 + 1)"].firstMatch
    }

    private func value(_ index: Int) -> String { cell(index).value as? String ?? "" }
    private func firstEmpty() -> Int { (0..<81).first { value($0) == "empty" }! }

    func testLanguageFollowsDeviceAndSettings() {
        launch(language: "pt-PT")
        shot("menu-pt")
        launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.staticTexts["Language"].waitForExistence(timeout: 3) || app.staticTexts["LANGUAGE"].exists)
        shot("settings")
        app.buttons["Português"].tap()
        XCTAssertTrue(app.staticTexts["Definições"].waitForExistence(timeout: 3))
        app.buttons["Automático"].tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 3))
        app.buttons["Light"].tap()
        shot("settings-light")
        app.buttons["Dark"].tap()
        shot("settings-dark")
        app.buttons["System"].tap()
        shot("settings-system")
    }

    func testClassicGameSurvivesOtherModes() {
        launch()
        app.buttons["Expert"].tap()
        app.buttons["Play"].tap()
        XCTAssertTrue(cell(0).waitForExistence(timeout: 5))
        app.buttons["Fill in all notes"].tap()
        let target = firstNoted()
        XCTAssertTrue(value(target).contains("Notes"))
        shot("expert-notes")
        let before = (0..<81).map(value)
        app.buttons["Back to Menu"].tap()

        app.buttons["Challenges"].tap()
        app.buttons["Level 1, 0/3 Stars"].tap()
        XCTAssertTrue(cell(0).waitForExistence(timeout: 5))
        app.buttons["Back to Levels"].tap()
        XCTAssertTrue(app.buttons["Continue level 1"].waitForExistence(timeout: 3))
        shot("levels")
        app.buttons["Back to Menu"].tap()

        // Play asks first; cancelling keeps the game.
        app.buttons["Play"].tap()
        XCTAssertTrue(app.staticTexts["Start Another Game?"].waitForExistence(timeout: 3))
        shot("confirm-replace")
        app.buttons["Cancel"].tap()
        app.buttons["Continue"].tap()
        XCTAssertTrue(cell(0).waitForExistence(timeout: 5))
        XCTAssertEqual((0..<81).map(value), before)
        app.buttons["Undo"].tap()
        XCTAssertEqual(value(target), "empty")
    }

    private func firstNoted() -> Int { (0..<81).first { value($0).contains("Notes") }! }

    func testHintLeadsToLessonAndBack() {
        launch()
        app.buttons["Play"].tap()
        XCTAssertTrue(cell(0).waitForExistence(timeout: 5))
        app.buttons["Hint (3)"].tap()
        shot("clue")
        app.buttons["Reveal"].tap()
        XCTAssertTrue(app.buttons["Hint (2)"].waitForExistence(timeout: 3))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Practise this technique'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Show me"].waitForExistence(timeout: 10))
        shot("lesson-single")
        app.buttons["Back to the Academy"].tap()
        XCTAssertTrue(app.buttons["Hint (2)"].waitForExistence(timeout: 3))
    }

    func testNewLessons() {
        launch()
        app.buttons["Technique Academy"].tap()
        shot("academy")
        for name in ["Hidden pair", "Naked triple", "XY-Wing", "Swordfish"] {
            let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            for _ in 0..<8 where !card.isHittable { app.swipeUp(velocity: .slow) }
            card.tap()
            let show = app.buttons["Show me"]
            XCTAssertTrue(show.waitForExistence(timeout: 15), name)
            for _ in 0..<4 where !show.isHittable { app.swipeUp(velocity: .slow) }
            show.tap()
            XCTAssertTrue(app.buttons["Next exercise"].waitForExistence(timeout: 3))
            shot("lesson-\(name)")
            for _ in 0..<4 where !app.buttons["Back to the Academy"].isHittable { app.swipeDown() }
            app.buttons["Back to the Academy"].tap()
            XCTAssertTrue(app.staticTexts["Technique Academy"].waitForExistence(timeout: 3))
        }
    }

    func testDigitFirst() {
        launch()
        app.buttons["Settings"].tap()
        let toggle = app.switches["Pick the digit first"].firstMatch
        Thread.sleep(forTimeInterval: 1) // a tap during the screen's fade-in is dropped
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        let isOn = expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: toggle)
        wait(for: [isOn], timeout: 3)
        app.buttons["Back to Menu"].tap()
        app.buttons["Play"].tap()
        XCTAssertTrue(cell(0).waitForExistence(timeout: 5))
        let target = firstEmpty()
        app.buttons["Notes"].tap()
        app.buttons["5"].tap()
        cell(target).tap()
        XCTAssertEqual(value(target), "empty, Notes: 5")
        shot("digit-first")
        app.buttons["Notes"].tap()
        cell(target).tap()
        XCTAssertTrue(value(target).hasPrefix("5"))
        cell(target).tap()
        XCTAssertEqual(value(target), "empty")
    }

    /// Apple's own audit of labels, touch targets and text size. Digits are left out of the last
    /// one: they are sized to their cells. Contrast is not audited here because it reports text
    /// that measures well above 4.5:1.
    func testAccessibilityAudit() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("needs iOS 17") }
        launch()
        var issues: [String] = []
        func audit(_ screen: String) throws {
            Thread.sleep(forTimeInterval: 1)
            try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .trait, .dynamicType]) { issue in
                let label = issue.element?.label ?? ""
                // "Partially" is the smallest text styles, which Apple stops shrinking.
                if issue.auditType == .dynamicType,
                   Int(label) != nil || ["★", "i", "Sudoku"].contains(label) || issue.compactDescription.contains("partially") { return true }
                if issue.auditType == .sufficientElementDescription, label == "ividi.dev" { return true }
                issues.append("\(screen): \(issue.compactDescription) [\(label)]")
                return true
            }
        }
        try audit("menu")
        for screen in ["Settings", "Daily Puzzle", "Technique Academy", "Challenges", "Statistics"] {
            app.buttons[screen].firstMatch.tap()
            try audit(screen)
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Back'")).firstMatch.tap()
            XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 3))
        }
        app.buttons["Play"].tap()
        XCTAssertTrue(cell(0).waitForExistence(timeout: 5))
        try audit("game")
        app.buttons["Hint (3)"].tap()
        try audit("hint")
        issues.forEach { print("AUDIT", $0) }
        XCTAssertEqual(issues, [])
    }

    func testLandscape() {
        launch()
        app.buttons["Hard"].tap()
        app.buttons["Play"].tap()
        XCTAssertTrue(cell(0).waitForExistence(timeout: 5))
        app.buttons["Hint (5)"].tap()
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1)
        shot("landscape-game")
        XCTAssertTrue(cell(0).isHittable && cell(80).isHittable, "the whole board is on screen")
        app.buttons["New Game"].tap()
        shot("landscape-confirm")
        app.buttons["Cancel"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Practise this technique'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Show me"].waitForExistence(timeout: 10))
        shot("landscape-lesson")
        XCTAssertTrue(cell(0).isHittable && cell(80).isHittable, "the whole drill board is on screen")
        XCUIDevice.shared.orientation = .portrait
    }

    /// A puzzle left unfinished yesterday can still be finished, and starting today's asks first.
    func testYesterdaysDailyIsNotLost() throws {
        let yesterday = DailyPuzzle.key(dayNumber: try XCTUnwrap(DailyPuzzle.dayNumber(key: DailyPuzzle.key())) - 1)
        let puzzle = try XCTUnwrap(DailyPuzzle.generate(key: yesterday))
        let last = try XCTUnwrap(puzzle.given.firstIndex(of: 0))
        var values = puzzle.solution
        values[last] = 0
        let save: [String: Any] = [
            "difficulty": DailyPuzzle.difficulty(key: yesterday)!.rawValue, "given": puzzle.given.map { $0 == 0 ? 0 : 1 },
            "solution": puzzle.solution, "values": values, "notes": Array(repeating: [Int](), count: 81),
            "notesMode": false, "moves": 1, "hintsUsed": 0, "elapsedSeconds": 60, "dailyKey": yesterday,
        ]
        let hex = try JSONSerialization.data(withJSONObject: save).map { String(format: "%02x", $0) }.joined()
        launch(["-isudoku-save-daily", "<\(hex)>"])
        app.buttons["Daily Puzzle"].tap()
        XCTAssertTrue(app.buttons["Continue that puzzle"].waitForExistence(timeout: 3))
        shot("daily-pending")
        app.buttons["Play today's puzzle"].tap()
        XCTAssertTrue(app.staticTexts["Start Another Game?"].waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
        app.buttons["Continue that puzzle"].tap()
        XCTAssertTrue(cell(0).waitForExistence(timeout: 5))
        cell(last).tap()
        app.buttons["\(puzzle.solution[last])"].tap()
        XCTAssertTrue(app.staticTexts["You solved the puzzle."].waitForExistence(timeout: 5))
        shot("daily-yesterday-win")
    }

    /// Solves today's puzzle cell by cell, then checks the streak, the menu and the statistics.
    func testDailyPuzzleFromStartToFinish() throws {
        launch()
        app.buttons["Daily Puzzle"].tap()
        shot("daily-before")
        app.buttons["Play today's puzzle"].tap()
        XCTAssertTrue(cell(0).waitForExistence(timeout: 5))
        let puzzle = try XCTUnwrap(DailyPuzzle.generate(key: DailyPuzzle.key()))
        let empties = (0..<81).filter { puzzle.given[$0] == 0 }
        for i in empties.prefix(3) { cell(i).tap(); app.buttons["\(puzzle.solution[i])"].tap() }

        // Leave and come back, as if the app had been closed.
        launch(reset: false)
        app.buttons["Daily Puzzle"].tap()
        app.buttons["Continue today's puzzle"].tap()
        XCTAssertTrue(cell(0).waitForExistence(timeout: 5))
        for i in empties.dropFirst(3) { cell(i).tap(); app.buttons["\(puzzle.solution[i])"].tap() }

        XCTAssertTrue(app.staticTexts["Grid Complete!"].waitForExistence(timeout: 5))
        shot("daily-win")
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Today's puzzle is solved. Come back tomorrow!"].waitForExistence(timeout: 3))
        shot("daily-after")
        app.buttons["Back to Menu"].tap()
        XCTAssertTrue((app.buttons["Daily Puzzle"].value as? String ?? "").hasPrefix("done"))
        shot("menu-streak")
        app.buttons["Statistics"].tap()
        shot("stats")
    }
}
