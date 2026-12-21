import XCTest

/// Simulator only. Before this test install the debug app and seed
/// tmp/record-fixture.mp4 inside its *data* container with a synthetic workout.
@MainActor final class RecordingUITests:XCTestCase {
    private func shot(_ name:String) {
        let file=XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        file.name=name;file.lifetime = .keepAlways
        add(file)
    }
    private func tap(_ app:XCUIApplication,_ key:String,file:StaticString=#filePath,line:UInt=#line) {
        let button=app.buttons[key].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout:7),String(app.debugDescription.prefix(5600)),file:file,line:line)
        button.tap()
    }
    private func launch(reset:Bool=true) throws -> XCUIApplication {
        #if targetEnvironment(simulator)
        continueAfterFailure=false
        let app=XCUIApplication()
        app.launchArguments=["-isolatedCoach","-fixtureCamera"]+(reset ? ["-resetCoach"] : [])
        app.launch()
        return app
        #else
        throw XCTSkip("Requires an isolated test simulator and a fixture.")
        #endif
    }
    private func start(_ app:XCUIApplication) throws {
        tap(app,"私教")
        tap(app,"poseCoach")
        XCTAssertTrue(app.buttons["startVideo"].waitForExistence(timeout:6))
        shot("RecordHome")
        tap(app,"startVideo")
        let skip=app.buttons["poseStartNow"]
        if skip.waitForExistence(timeout:3) { skip.tap() }
        let tag=app.buttons["tagSet"]
        _=tag.waitForExistence(timeout:5)
        try XCTSkipIf(app.staticTexts["模拟镜头不可用，请检查测试文件。"].exists,"Seed tmp/record-fixture.mp4 in simulator data container.")
        XCTAssertTrue(app.buttons["saveVideo"].exists,app.debugDescription)
        let clock=app.staticTexts["videoElapsed"].firstMatch
        let advanced=XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == true AND label != '00:00'"),object:clock)
        XCTAssertEqual(XCTWaiter.wait(for:[advanced],timeout:32),.completed,app.debugDescription)
        XCTAssertTrue(tag.isEnabled)
    }

    func testCancelFramingBeforeFirstFrame() throws {
        let app=try launch()
        tap(app,"私教")
        tap(app,"poseCoach")
        tap(app,"startVideo")
        let skip=app.buttons["poseStartNow"]
        let appeared=skip.waitForExistence(timeout:4)
        try XCTSkipIf(app.staticTexts["模拟镜头不可用，请检查测试文件。"].exists,"Missing fixture.")
        XCTAssertTrue(appeared)
        XCTAssertFalse(app.buttons["tagSet"].exists)
        XCTAssertFalse(app.staticTexts["videoElapsed"].exists)
        tap(app,"poseStop")
        XCTAssertTrue(app.buttons["startVideo"].waitForExistence(timeout:4))
        XCTAssertTrue(app.buttons["startVideo"].isEnabled)
        XCTAssertFalse(app.buttons["playSaved"].exists)
    }

    func testContinuousRecording() throws {
        var app=try launch()
        try start(app)
        tap(app,"tagSet")
        shot("Recording")
        tap(app,"switchVideoMovement")
        XCTAssertTrue(app.buttons["recordPick-bent-over-row"].firstMatch.waitForExistence(timeout:6),app.debugDescription)
        shot("ExerciseSelector")
        tap(app,"recordPick-bent-over-row")
        tap(app,"tagSet")
        shot("SecondActivity")
        tap(app,"saveVideo")
        XCTAssertTrue(app.buttons["playSaved"].firstMatch.waitForExistence(timeout:15),app.debugDescription)
        shot("FinishRecording")
        tap(app,"playSaved")
        tap(app,"playRecording")
        tap(app,"recordingSpeed")
        XCTAssertEqual(app.buttons.matching(identifier:"mark-exercise").count,2)
        XCTAssertEqual(app.buttons.matching(identifier:"mark-set").count,2)
        shot("ReviewRecording")
        tap(app,"mark-set")
        app.terminate()
        app=try launch(reset:false)
        tap(app,"我的")
        tap(app,"openRecordings")
        XCTAssertTrue(app.buttons["recordingItem"].firstMatch.waitForExistence(timeout:7),app.debugDescription)
        shot("VideoLibrary")
        tap(app,"recordingItem")
        tap(app,"removeVideo")
        tap(app,"删除录像")
        XCTAssertTrue(app.staticTexts["还没有训练录像"].firstMatch.waitForExistence(timeout:7),app.debugDescription)
    }

    func testSafeBackgroundStop() throws {
        let app=try launch()
        try start(app)
        tap(app,"tagSet")
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for:.runningBackground,timeout:8))
        app.activate()
        XCTAssertTrue(app.buttons["playSaved"].firstMatch.waitForExistence(timeout:12),app.debugDescription)
        XCTAssertFalse(app.buttons["saveVideo"].exists)
        shot("Interrupted")
    }
}
