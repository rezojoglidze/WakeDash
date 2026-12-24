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
        // The simulator may speak another language, or have been left in one by a test.
        app.launchArguments = arguments + (arguments.contains("-AppleLanguages") ? [] : ["-AppleLanguages", "(en)"])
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

    /// Kept with the test results, to look at the screens a test went through.
    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func button(startingWith text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    private func text(startingWith text: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    private func currentAnswer() throws -> Int {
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
        return result
    }

    private func solveProblem(snapping name: String? = nil) throws {
        var rest = try currentAnswer()
        for stone in [50, 10, 1] {
            while rest >= stone {
                app.buttons["Add \(stone)"].tap()
                rest -= stone
            }
        }
        if let name { snap(name) }
        app.buttons["Give it to Pebble"].tap()
    }

    // MARK: - First launch

    func testFirstLaunchEndsWithAnAlarmSet() throws {
        launch("-hasOnboarded", "NO")
        try setFirstAlarm()
    }

    /// Setting an alarm used to freeze the app after "Allow", with the button disabled. It was a matter of timing,
    /// so one pass proves little: repeat this on a fresh install after changing how the permission is read.
    func testFirstLaunchCanSetAOneTimeAlarm() throws {
        launch("-hasOnboarded", "NO")
        XCTAssertTrue(app.buttons["Repeat"].waitForExistence(timeout: 15))
        app.buttons["Repeat"].tap()
        app.buttons["Once"].tap()
        try setFirstAlarm()
    }

    private func setFirstAlarm() throws {
        let confirm = button(startingWith: "Hold on until")
        XCTAssertTrue(confirm.waitForExistence(timeout: 15))
        confirm.tap()
        try allowAlarmsIfAsked()
        XCTAssertTrue(text(startingWith: "Pebble drifts for").waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS \"Won’t ring\"")).firstMatch.exists)
    }

    // MARK: - The editor

    private func openEditor(_ arguments: String...) {
        app.launchArguments = ["-hasOnboarded", "YES", "-demoAlarms", "-screen", "editor"] + arguments
        app.launch()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 15))
    }

    private var hour: XCUIElement { app.descendants(matching: .any)["Hour"].firstMatch }
    private var minutes: XCUIElement { app.descendants(matching: .any)["Minutes"].firstMatch }

    /// The wheels are read once they have come to rest.
    private func waitFor(_ wheel: XCUIElement, _ value: String) {
        let predicate = NSPredicate(format: "value BEGINSWITH %@", value)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: wheel)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 5), .completed, "\(wheel.value ?? "nothing") instead of \(value)")
    }

    func testOnlyTheDigitsSetTheTime() {
        openEditor()
        waitFor(hour, "7")
        waitFor(minutes, "0")

        // The next number is one row away: a tap goes there, and so does dragging by one row.
        let middle = CGVector(dx: 0.85, dy: 0.5)
        hour.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.84)).tap()
        waitFor(hour, "8")
        let digits = minutes.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
        digits.press(forDuration: 0.05, thenDragTo: digits.withOffset(CGVector(dx: 0, dy: -64)), withVelocity: .slow, thenHoldForDuration: 0.1)
        waitFor(minutes, "5")

        // What users do next: swipe up to get to the settings. The time has to stay.
        let settings = button(startingWith: "Sound").coordinate(withNormalizedOffset: middle)
        settings.press(forDuration: 0.02, thenDragTo: settings.withOffset(CGVector(dx: 0, dy: -260)), withVelocity: .fast, thenHoldForDuration: 0)
        app.swipeUp()
        app.swipeDown()
        waitFor(minutes, "5")
        waitFor(hour, "8")
        snap("editor-wheel")
    }

    func testAnExactTimeCanBeTyped() {
        openEditor()
        app.buttons["Type the time"].tap()
        XCTAssertTrue(app.buttons["Set the time"].waitForExistence(timeout: 5))
        for digit in ["6", "5", "2"] { app.buttons[digit].firstMatch.tap() }
        snap("editor-typed")
        app.buttons["Set the time"].tap()
        waitFor(hour, "6")
        waitFor(minutes, "52")
        snap("editor-exact")
        app.buttons["Save"].tap()
        XCTAssertTrue(button(startingWith: "6:52").waitForExistence(timeout: 5))
    }

    func testEverySettingOpensFromTheEditor() {
        openEditor()
        for (stone, title) in [
            ("Mornings", "Which mornings?"), ("To stop it", "Bring Pebble back"), ("Sound", "Morning sound"),
            ("After that", "And after that?"),
        ] {
            button(startingWith: stone).tap()
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
            if stone == "Mornings" {
                app.buttons["Every week"].tap()
                let skip = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Skip '")).firstMatch
                XCTAssertTrue(skip.waitForExistence(timeout: 5))
                skip.switches.firstMatch.tap()
            }
            snap("sheet-\(stone)")
            app.buttons["Done"].tap()
            XCTAssertTrue(app.staticTexts[title].waitForNonExistence(timeout: 5))
        }
        button(startingWith: "Name").tap()
        app.textFields.firstMatch.typeText("Gym")
        app.alerts.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Name, Gym"].waitForExistence(timeout: 5))
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5), "The next morning was skipped")
        snap("home-skipped")
        app.buttons["Undo"].tap()
        XCTAssertTrue(text(startingWith: "Pebble drifts for").waitForExistence(timeout: 5))
    }

    func testTheAlarmRehearsalRunsAboveTheEditor() throws {
        openEditor()
        button(startingWith: "Try it").tap()
        XCTAssertTrue(app.buttons["Pull it back"].waitForExistence(timeout: 15))
        app.buttons["Stop"].tap()
        XCTAssertTrue(app.staticTexts["Without the mission, it rings again in 2 min."].waitForExistence(timeout: 5))
        snap("ringing-stopped")
        app.buttons["Pull it back"].tap()
        XCTAssertTrue(app.buttons["Add 1"].waitForExistence(timeout: 5))
        app.buttons["Add 1"].tap()
        app.buttons["Give it to Pebble"].tap()
        for index in 0..<3 { try solveProblem(snapping: "stones-\(index)") }
        XCTAssertTrue(app.staticTexts["Nicely done"].waitForExistence(timeout: 15))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 15))
    }

    func testSumsCanBeTyped() throws {
        launch("-hasOnboarded", "YES", "-demoAlarms", "-screen", "math", "-usesNumberKeys", "YES")
        XCTAssertTrue(app.buttons["Use stones"].waitForExistence(timeout: 15))
        for digit in String(try currentAnswer()) { app.buttons[String(digit)].tap() }
        snap("keys")
        app.buttons["Submit answer"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["1 of 3 done"].waitForExistence(timeout: 5))
        app.buttons["Use stones"].tap()
        XCTAssertTrue(app.buttons["Add 50"].waitForExistence(timeout: 5))
    }

    func testABarcodeIsRegisteredAndScannedInTheRehearsal() {
        openEditor("-demoCamera", "4006381333931")
        button(startingWith: "To stop it").tap()
        button(startingWith: "Dive").tap()
        snap("sheet-dive")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["To stop it, Scan a code"].waitForExistence(timeout: 5))
        // Saving without a code leads to where it is missing.
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Scan a code"].waitForExistence(timeout: 5))
        app.buttons["Scan a code"].tap()
        XCTAssertTrue(app.buttons["Use this code"].waitForExistence(timeout: 15))
        snap("code-found")
        app.buttons["Use this code"].tap()
        XCTAssertTrue(app.buttons["Scan another code"].waitForExistence(timeout: 15))
        app.buttons["Done"].tap()
        scanInTheRehearsal()
    }

    func testAnyCodeNeedsNoRegistration() {
        openEditor("-demoCamera", "https://example.com")
        button(startingWith: "To stop it").tap()
        button(startingWith: "Dive").tap()
        app.buttons["Any code"].tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["To stop it, Any barcode"].waitForExistence(timeout: 5))
        scanInTheRehearsal()
    }

    private func scanInTheRehearsal() {
        button(startingWith: "Try it").tap()
        XCTAssertTrue(app.buttons["Dive for it"].waitForExistence(timeout: 15))
        app.buttons["Dive for it"].tap()
        XCTAssertTrue(app.staticTexts["Nicely done"].waitForExistence(timeout: 15))
    }

    func testTheRaftAndSettingsOpenFromTheSand() {
        launch("-hasOnboarded", "YES", "-demoAlarms", "-seedDemoData")
        XCTAssertTrue(app.buttons["Your raft"].waitForExistence(timeout: 15))
        app.buttons["Your raft"].tap()
        XCTAssertTrue(app.staticTexts["Your raft"].waitForExistence(timeout: 5))
        app.swipeUp()
        snap("raft-chart")
        app.buttons["Close"].tap()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Arctic"].waitForExistence(timeout: 5))
        app.buttons["Arctic"].tap()
        snap("settings-arctic")
        app.buttons["Bay"].tap()
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["New alarm"].waitForExistence(timeout: 5))
    }

    /// The demo has one alarm more than fits: the one that is off lies under the sand.
    func testTheMarkerBringsUpTheAlarmsUnderTheSand() {
        launch("-hasOnboarded", "YES", "-demoAlarms", "-seedDemoData")
        let marker = app.buttons["1 more alarm"]
        XCTAssertTrue(marker.waitForExistence(timeout: 15))
        marker.tap()
        XCTAssertTrue(marker.waitForNonExistence(timeout: 5))
        XCTAssertTrue(button(startingWith: "7:00").isHittable)
        snap("alarms-brought-up")
    }

    // MARK: - Languages

    /// Without arguments for the language: those would win over what is chosen in the app.
    private func launchAsChosen() {
        app.launchArguments = ["-hasOnboarded", "YES", "-demoAlarms", "-seedDemoData"]
        app.launch()
    }

    private func choose(language: String, in settings: String) {
        app.buttons[settings].tap()
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Language' OR label BEGINSWITH 'ენა'")).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        while !picker.isHittable { app.swipeUp(velocity: .slow) }
        picker.tap()
        app.buttons[language].tap()
    }

    func testAnotherLanguageIsSpokenAtOnceAndAfterARestart() {
        launchAsChosen()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 15), "The simulator has to be in English")
        choose(language: "ქართული", in: "Settings")
        XCTAssertTrue(app.staticTexts["პარამეტრები"].waitForExistence(timeout: 5))
        snap("ka-settings-switched")
        app.buttons["დახურვა"].tap()
        XCTAssertTrue(app.buttons["ახალი მაღვიძარა"].waitForExistence(timeout: 5))
        XCTAssertTrue(text(startingWith: "კენჭი დრეიფობს").exists, "Also what isn't a plain text of SwiftUI")
        snap("ka-home-switched")

        launchAsChosen()
        XCTAssertTrue(app.buttons["ახალი მაღვიძარა"].waitForExistence(timeout: 15))
        choose(language: "სისტემის ენა", in: "პარამეტრები")
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 5))
    }

    /// Opens what `Scripts/screenshots.sh` can't reach. Look at the pictures: only an eye sees a text that is cut off.
    func testEverySheetInGeorgian() {
        launch("-hasOnboarded", "YES", "-demoAlarms", "-seedDemoData", "-demoCamera", "4006381333931", "-AppleLanguages", "(ka)")
        XCTAssertTrue(app.buttons["ახალი მაღვიძარა"].waitForExistence(timeout: 15))
        app.buttons["ახალი მაღვიძარა"].tap()
        for (index, stone) in ["დღეები", "გასათიშად", "ხმა", "ამის შემდეგ"].enumerated() {
            XCTAssertTrue(button(startingWith: stone).waitForExistence(timeout: 5))
            button(startingWith: stone).tap()
            XCTAssertTrue(app.buttons["მზადაა"].waitForExistence(timeout: 5))
            snap("ka-sheet-\(index)")
            if stone == "გასათიშად" {
                button(startingWith: "ყვინთვა").tap()
                snap("ka-sheet-dive")
                app.buttons["კოდის სკანირება"].tap()
                XCTAssertTrue(app.buttons["ამ კოდის გამოყენება"].waitForExistence(timeout: 10))
                snap("ka-scan")
                app.buttons["ამ კოდის გამოყენება"].tap()
            }
            app.buttons["მზადაა"].tap()
        }
        app.buttons["აკრიფე დრო"].tap()
        XCTAssertTrue(app.buttons["მზადაა"].waitForExistence(timeout: 5))
        snap("ka-type")
        app.buttons["მზადაა"].tap()
        snap("ka-editor")
    }

    func testTheWayOutInGeorgian() {
        launch("-hasOnboarded", "YES", "-demoAlarms", "-seedDemoData", "-screen", "wake", "-AppleLanguages", "(ka)")
        XCTAssertTrue(app.buttons["გიჭირს?"].waitForExistence(timeout: 15))
        snap("ka-mission")
        app.buttons["გიჭირს?"].tap()
        XCTAssertTrue(button(startingWith: "საგანგებო გათიშვა").waitForExistence(timeout: 5))
        snap("ka-help")
        button(startingWith: "საგანგებო გათიშვა").tap()
        XCTAssertTrue(app.buttons["მაღვიძარას დატოვება"].waitForExistence(timeout: 5))
        snap("ka-emergency")
        XCTAssertTrue(app.buttons["დახურვა"].waitForExistence(timeout: 20))
        snap("ka-stopped")
    }

    // MARK: - Real alarms. Each takes one to three minutes, because AlarmKit works in whole minutes.

    private func ringForReal() throws {
        launch("-hasOnboarded", "YES", "-ringSoon")
        try allowAlarmsIfAsked()
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(alarmAlert.waitForExistence(timeout: 90), "The alarm didn't ring")
    }

    private var alarmAlert: XCUIElement { springboard.buttons["Pull it back"] }

    private func finishMission() throws {
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        for _ in 0..<2 { try solveProblem() }
        XCTAssertTrue(app.staticTexts["Got you."].waitForExistence(timeout: 15))
        snap("got-you")
        app.buttons["Swim off"].tap()
        XCTAssertTrue(app.buttons["New alarm"].waitForExistence(timeout: 15))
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
