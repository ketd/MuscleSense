import XCTest

@MainActor
final class CoachToolsTests: XCTestCase {
    private func app() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedCoach","-resetCoach"]
        app.launch()
        return app
    }
    private func shot(_ name:String) {
        let file = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        file.name = name
        file.lifetime = .keepAlways
        add(file)
    }
    private func press(_ app:XCUIApplication,_ key:String,file:StaticString = #filePath,line:UInt = #line) {
        let button = app.buttons[key].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout:8),String(app.debugDescription.prefix(7000)),file:file,line:line)
        button.tap()
    }

    func testTools() {
        let app = app()
        press(app,"私教")
        XCTAssertTrue(app.buttons["askCoach"].waitForExistence(timeout:8))
        shot("ToolsHome")
        press(app,"poseCoach")
        XCTAssertTrue(app.buttons["poseCamera"].waitForExistence(timeout:8))
        shot("PoseStart")
        press(app,"poseExercise-plank")
        shot("PosePlank")
        app.navigationBars.buttons.firstMatch.tap()
        press(app,"askCoach")
        press(app,"chatSettings")
        press(app,"动作资料")
        press(app,"useCoach")
        press(app,"chatPrompt0")
        XCTAssertTrue(app.staticTexts["本地动作资料"].waitForExistence(timeout:5),app.debugDescription)
        shot("LocalGuide")
        app.navigationBars.buttons.firstMatch.tap()
        press(app,"我的")
        press(app,"openHealth")
        XCTAssertTrue(app.navigationBars["健康同步"].waitForExistence(timeout:8))
        shot("HealthRead")
        if app.buttons["写入训练"].exists {
            press(app,"写入训练")
            shot("HealthWrite")
        }
    }

    // A real local Chat Completions server is optional. No remote credentials or personal data.
    func testLoopbackModel() throws {
        let address = URL(string:"http://127.0.0.1:18089/health")!
        let status = try? Data(contentsOf:address)
        try XCTSkipUnless(status != nil,"Start a loopback model on port 18089 to run this integration check.")
        let app = app()
        press(app,"私教")
        press(app,"askCoach")
        press(app,"chatSettings")
        press(app,"自定义服务")
        press(app,"使用本机测试地址")
        press(app,"useCoach")
        press(app,"chatPrompt0")
        XCTAssertTrue(app.buttons["chatConfirm"].waitForExistence(timeout:5))
        shot("ReviewChat")
        press(app,"chatConfirm")
        XCTAssertTrue(app.staticTexts["模型选取 · 动作库原文"].waitForExistence(timeout:85),app.debugDescription)
        shot("ModelChat")
        let field = app.textFields["chatInput"].firstMatch
        if field.exists {
            field.tap()
            field.typeText("What is a training split?")
            press(app,"sendChat")
            press(app,"chatConfirm")
            XCTAssertTrue(app.staticTexts["模型回答 · 请核对"].waitForExistence(timeout:85))
            shot("ModelPlan")
        }
        press(app,"清空对话")
        XCTAssertTrue(app.buttons["chatPrompt0"].waitForExistence(timeout:5))
    }
}
