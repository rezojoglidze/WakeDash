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
        try setFirstAlarm("Weekdays")
    }

    /// Setting an alarm used to freeze the app after "Allow", with the button disabled. It was a matter of timing,
    /// so one pass proves little: repeat this on a fresh install after changing how the permission is read.
    func testFirstLaunchCanSetAOneTimeAlarm() throws {
        launch("-hasOnboarded", "NO", "-onboardingStep", "alarm")
        try setFirstAlarm("Once")
    }

    private func setFirstAlarm(_ rhythm: String) throws {
        let confirm = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Wake me at'")).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 15))
        app.buttons[rhythm].tap()
        confirm.tap()
        try allowAlarmsIfAsked()
        XCTAssertTrue(app.navigationBars["Alarms"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Next alarm'")).firstMatch.exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS \"Won't ring\"")).firstMatch.exists)
    }

    func testTheAlarmPreviewRunsAboveTheEditor() throws {
        launch("-hasOnboarded", "YES", "-demoAlarms", "-screen", "editor")
        let preview = app.buttons["Preview this alarm"]
        XCTAssertTrue(preview.waitForExistence(timeout: 15))
        preview.tap()
        XCTAssertTrue(app.buttons["Solve to wake up"].waitForExistence(timeout: 15))
        app.buttons["Stop"].tap()
        XCTAssertTrue(app.staticTexts["Without the mission, it rings again in 2 min."].waitForExistence(timeout: 5))
        app.buttons["Solve to wake up"].tap()
        for _ in 0..<3 { try solveProblem() }
        XCTAssertTrue(app.staticTexts["Nicely done"].waitForExistence(timeout: 15))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["New alarm"].waitForExistence(timeout: 15))
    }

    func testABarcodeIsRegisteredAndScannedInThePreview() {
        launch("-hasOnboarded", "YES", "-demoAlarms", "-demoCamera", "4006381333931", "-screen", "editor")
        XCTAssertTrue(app.navigationBars["New alarm"].waitForExistence(timeout: 15))
        app.swipeUp()
        app.buttons["Barcode"].tap()
        XCTAssertFalse(app.buttons["Save"].isEnabled, "A barcode mission needs a code")
        app.buttons["Scan a code"].tap()
        XCTAssertTrue(app.buttons["Use this code"].waitForExistence(timeout: 15))
        app.buttons["Use this code"].tap()
        XCTAssertTrue(app.buttons["Scan another code"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Save"].isEnabled)
        app.buttons["Preview this alarm"].tap()
        XCTAssertTrue(app.buttons["Scan to wake up"].waitForExistence(timeout: 15))
        app.buttons["Scan to wake up"].tap()
        XCTAssertTrue(app.staticTexts["Nicely done"].waitForExistence(timeout: 15))
    }

    func testAnyCodeNeedsNoRegistration() {
        launch("-hasOnboarded", "YES", "-demoAlarms", "-demoCamera", "https://example.com", "-screen", "editor")
        XCTAssertTrue(app.navigationBars["New alarm"].waitForExistence(timeout: 15))
        app.swipeUp()
        app.buttons["Barcode"].tap()
        app.buttons["Any code"].tap()
        XCTAssertTrue(app.buttons["Save"].isEnabled)
        app.buttons["Preview this alarm"].tap()
        XCTAssertTrue(app.buttons["Scan to wake up"].waitForExistence(timeout: 15))
        app.buttons["Scan to wake up"].tap()
        XCTAssertTrue(app.staticTexts["Nicely done"].waitForExistence(timeout: 15))
    }

    // MARK: - Real alarms. Each takes one to three minutes, because AlarmKit works in whole minutes.

    private func ringForReal() throws {
        launch("-hasOnboarded", "YES", "-ringSoon")
        try allowAlarmsIfAsked()
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(alarmAlert.waitForExistence(timeout: 90), "The alarm didn't ring")
    }

    private var alarmAlert: XCUIElement { springboard.buttons["Solve to wake up"] }

    private func finishMission() throws {
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        for _ in 0..<2 { try solveProblem() }
        XCTAssertTrue(app.staticTexts["Good morning!"].waitForExistence(timeout: 15))
        app.buttons["I'm up"].tap()
        XCTAssertTrue(app.navigationBars["Alarms"].waitForExistence(timeout: 15))
    }

    func testARealAlarmOpensTheMissionAndStopsOnceSolved() throws {
        try ringForReal()
        alarmAlert.tap()
        try finishMission()
    }

    /// Stop runs our intent in the background, which has to bring the alarm back.
    func testStoppingWithoutSolvingRingsAgain() throws {
        try ringForReal()
        springboard.buttons["Stop"].firstMatch.tap()
        XCTAssertTrue(alarmAlert.waitForNonExistence(timeout: 10))
        XCTAssertTrue(alarmAlert.waitForExistence(timeout: 90), "It didn't ring again")
        alarmAlert.tap()
        try finishMission()
    }

    /// The app is gone and the alert is swiped away, so nothing but the scheduled backups can ring.
    func testSwipingTheAlertAwayRingsAgain() throws {
        try ringForReal()
        let start = alarmAlert.coordinate(withNormalizedOffset: CGVector(dx: -1, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -200)))
        XCTAssertTrue(alarmAlert.waitForNonExistence(timeout: 15), "The alert can't be swiped away here")
        XCTAssertTrue(alarmAlert.waitForExistence(timeout: 90), "It didn't ring again")
        alarmAlert.tap()
        try finishMission()
    }
}
