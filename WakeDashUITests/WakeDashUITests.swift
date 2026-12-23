import XCTest

/// The paths unit tests can't reach: system prompts, windows, and an alarm that really rings.
@MainActor
final class WakeDashUITests: XCTestCase {
    private let app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() async throws {
        continueAfterFailure = false
    }

    private func launch(_ arguments: String...) {
        app.launchArguments = arguments
        app.launch()
    }

    /// Only the first request after installing shows the prompt.
    private func allowAlarmsIfAsked() throws {
        let allow = springboard.alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 8) { allow.tap() }
        // The iOS 27.2 and 27.3 simulators refuse without ever showing the prompt.
        if app.buttons["Open Settings"].waitForExistence(timeout: 2) {
            throw XCTSkip("This simulator denies AlarmKit. Use an iOS 27.0 simulator or a device.")
        }
    }

    private func solveProblem() throws {
        let problem = app.staticTexts.matching(
            NSPredicate(format: "label MATCHES %@", "[0-9]+( (plus|minus|times) [0-9]+)+")
        ).firstMatch
        XCTAssertTrue(problem.waitForExistence(timeout: 15))
        let words = problem.label.split(separator: " ").map(String.init)
        var result = try XCTUnwrap(Int(words[0]))
        for index in stride(from: 1, to: words.count, by: 2) {
            let value = try XCTUnwrap(Int(words[index + 1]))
            switch words[index] {
            case "plus": result += value
            case "minus": result -= value
            default: result *= value
            }
        }
        for digit in String(result) { app.buttons[String(digit)].tap() }
        app.buttons["Submit answer"].tap()
    }

    func testFirstLaunchEndsWithAnAlarmSet() throws {
        launch("-hasOnboarded", "NO")
        app.buttons["10"].tap()
        XCTAssertTrue(app.buttons["12"].exists, "A wrong answer must not move on")
        app.buttons["12"].tap()
        app.buttons["Set my first alarm"].tap()
        let confirm = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Wake me at'")).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 15))
        confirm.tap()
        try allowAlarmsIfAsked()
        XCTAssertTrue(app.navigationBars["Alarms"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Next alarm'")).firstMatch.exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS \"Won't ring\"")).firstMatch.exists)
    }

    func testThePracticeChallengeOpensAboveTheEditor() throws {
        launch("-hasOnboarded", "YES", "-demoAlarms", "-screen", "editor")
        let tryIt = app.buttons["Try the challenge"]
        XCTAssertTrue(tryIt.waitForExistence(timeout: 15))
        if !tryIt.isHittable { app.swipeUp() }
        tryIt.tap()
        for _ in 0..<3 { try solveProblem() }
        XCTAssertTrue(app.staticTexts["Nicely done"].waitForExistence(timeout: 15))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["New alarm"].waitForExistence(timeout: 15))
    }

    /// Takes up to a minute and a half: AlarmKit alarms have minute precision.
    func testARealAlarmOpensTheChallengeAndStopsOnceSolved() throws {
        launch("-hasOnboarded", "YES", "-ringSoon")
        try allowAlarmsIfAsked()
        XCUIDevice.shared.press(.home)
        let solve = springboard.buttons["Solve to wake up"]
        XCTAssertTrue(solve.waitForExistence(timeout: 90), "The alarm didn't ring")
        solve.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        for _ in 0..<2 { try solveProblem() }
        XCTAssertTrue(app.staticTexts["Good morning!"].waitForExistence(timeout: 15))
        app.buttons["I'm up"].tap()
        XCTAssertTrue(app.navigationBars["Alarms"].waitForExistence(timeout: 15))
    }
}
