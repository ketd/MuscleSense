import XCTest

@MainActor
final class BodyUITests:XCTestCase {
    private func start(reset:Bool = true) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedCoach"] + (reset ? ["-resetCoach"] : [])
        app.launch()
        tap(app,"我的")
        return app
    }
    private func tap(_ app:XCUIApplication,_ key:String,file:StaticString = #filePath,line:UInt = #line) {
        let b = app.buttons[key].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout:6),String(app.debugDescription.prefix(7500)),file:file,line:line)
        b.tap()
    }
    private func capture(_ title:String) {
        let shot = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        shot.name = title
        shot.lifetime = .keepAlways
        add(shot)
    }
    func testImportAndReview() {
        var app = start()
        capture("MyBody")
        tap(app,"openBody")
        tap(app,"importBody")
        tap(app,"bodyExample")
        capture("ImportBody")
        tap(app,"previewBody")
        let verify = app.switches["verifiedBody"].firstMatch
        XCTAssertTrue(verify.waitForExistence(timeout:6),app.debugDescription)
        verify.coordinate(withNormalizedOffset:CGVector(dx:0.93,dy:0.5)).tap()
        capture("ReviewBody")
        tap(app,"confirmBody")
        XCTAssertTrue(app.buttons["bodyRecord"].firstMatch.waitForExistence(timeout:6))
        capture("Trends")
        app.terminate()
        app = start(reset:false)
        capture("SavedBody")
        tap(app,"openBody")
        tap(app,"bodyRecord")
        XCTAssertTrue(app.buttons["editReading"].waitForExistence(timeout:6))
        capture("Reading")
        app.navigationBars.buttons.firstMatch.tap()
        tap(app,"importBody")
        tap(app,"bodyExample")
        tap(app,"previewBody")
        XCTAssertTrue(app.staticTexts["可导入 0 份 · 与历史重复 2 份"].waitForExistence(timeout:6),app.debugDescription)
        XCTAssertFalse(app.buttons["confirmBody"].isEnabled)
    }
    func testProfileReadings() {
        let app = start()
        tap(app,"editProfile")
        let height = app.textFields["profile-身高"].firstMatch
        XCTAssertTrue(height.waitForExistence(timeout:6))
        height.tap()
        height.typeText("180")
        let weight = app.textFields["profile-档案体重"].firstMatch
        weight.tap()
        weight.typeText("81")
        tap(app,"saveProfile")
        tap(app,"openBody")
        XCTAssertTrue(app.staticTexts["体质指数"].waitForExistence(timeout:6),app.debugDescription)
        tap(app,"带入今日测量")
        tap(app,"saveReading")
        tap(app,"bodyRecord")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label ENDSWITH %@", "25 kg/m²")).firstMatch.waitForExistence(timeout:6),app.debugDescription)
    }

    func testManualAndTape() {
        let app = start()
        tap(app,"openBody")
        tap(app,"newReading")
        XCTAssertTrue(app.buttons["measure3D"].waitForExistence(timeout:5),app.debugDescription)
        capture("NewBody")
        tap(app,"measure3D")
        tap(app,"tape-arm")
        let field = app.textFields["value-armL"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout:6),app.debugDescription)
        capture("Tape")
        field.tap()
        field.typeText("32")
        app.navigationBars.buttons.firstMatch.tap()
        tap(app,"saveReading")
        tap(app,"bodyRecord")
        XCTAssertTrue(app.staticTexts["左上臂围"].waitForExistence(timeout:5),app.debugDescription)
    }
}
