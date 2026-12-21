import XCTest

@MainActor
final class CoachUITests: XCTestCase {
    private func start(reset: Bool = true) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedCoach"] + (reset ? ["-resetCoach"] : [])
        app.launch()
        return app
    }

    private func shot(_ name: String) {
        let file = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        file.name = name
        file.lifetime = .keepAlways
        add(file)
    }

    private func press(_ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[identifier].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout:8), "\(identifier) \(app.debugDescription.prefix(8500))",file:file,line:line)
        button.tap()
    }

    func testPlanAndSaveSession() {
        var app = start()
        XCTAssertTrue(app.buttons["createPlan"].waitForExistence(timeout:10))
        shot("Today")
        press(app,"createPlan")
        XCTAssertTrue(app.buttons["savePlan"].waitForExistence(timeout:6))
        shot("Plan")
        let toggle = app.switches["alternate"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout:4))
        if !toggle.isHittable { app.swipeUp() }
        toggle.coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap()
        press(app,"savePlan")
        XCTAssertTrue(app.buttons["startWorkout"].waitForExistence(timeout:6),app.debugDescription)
        shot("Ready")
        press(app,"日历")
        XCTAssertTrue(app.buttons["adjustDay"].firstMatch.waitForExistence(timeout:5),app.debugDescription)
        shot("Calendar")
        press(app,"adjustDay")
        press(app,"休息一天，后续顺延")
        press(app,"undoChange")
        press(app,"今日")
        press(app,"startWorkout")
        XCTAssertTrue(app.buttons["sessionComplete"].waitForExistence(timeout:8),app.debugDescription)
        shot("Session")
        press(app,"sessionComplete")
        shot("Rest")
        press(app,"sessionMinimize")
        XCTAssertTrue(app.buttons["resumeSession"].waitForExistence(timeout:5))
        app.terminate()
        app = start(reset:false)
        press(app,"resumeSession")
        press(app,"sessionResume")
        press(app,"sessionFinish")
        press(app,"sessionConfirm")
        XCTAssertTrue(app.buttons["sessionClose"].waitForExistence(timeout:6),app.debugDescription)
        shot("Summary")
        press(app,"sessionClose")
        press(app,"我的")
        XCTAssertTrue(app.buttons["trainingRecord"].firstMatch.waitForExistence(timeout:5),app.debugDescription)
        shot("History")
        press(app,"openProgress")
        XCTAssertTrue(app.descendants(matching:.any)["atlas"].firstMatch.waitForExistence(timeout:8))
        shot("TrainingMap")
        app.terminate()
        app = start(reset:false)
        press(app,"trainingRecord")
        XCTAssertTrue(app.navigationBars["训练详情"].waitForExistence(timeout:5))
    }

    func testCustomSplit() {
        let app = start()
        press(app,"split-custom")
        let day = app.buttons["day-训练日 1"].firstMatch
        XCTAssertTrue(app.buttons["savePlan"].waitForExistence(timeout:6))
        XCTAssertFalse(app.buttons["savePlan"].isEnabled)
        if !day.isHittable { app.swipeUp() }
        press(app,"day-训练日 1")
        press(app,"addMove")
        press(app,"pickMove-push-up")
        press(app,"saveRoutine")
        press(app,"添加休息日")
        press(app,"savePlan")
        press(app,"startWorkout")
        press(app,"session3D")
        XCTAssertTrue(app.buttons["暂停"].waitForExistence(timeout:8),app.debugDescription)
        shot("Custom3D")
    }

    func testFiveAndCoach() {
        let app = start()
        press(app,"私教")
        XCTAssertTrue(app.buttons["split-five"].waitForExistence(timeout:5))
        shot("Coach")
        press(app,"split-five")
        press(app,"固定每周")
        press(app,"savePlan")
        press(app,"日历")
        XCTAssertTrue(app.buttons["下个月"].waitForExistence(timeout:5))
        shot("Five")
        press(app,"下个月")
        press(app,"上个月")
        press(app,"今天")
        press(app,"我的")
        press(app,"editProfile")
        XCTAssertTrue(app.buttons["saveProfile"].waitForExistence(timeout:5))
        shot("Profile")
        press(app,"saveProfile")
    }
}
