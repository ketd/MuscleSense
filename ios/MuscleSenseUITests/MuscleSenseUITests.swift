import XCTest

@MainActor
final class MuscleSenseUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedCoach","-showCatalog"]
        app.launch()
        XCTAssertTrue(app.buttons["exercise-push-up"].waitForExistence(timeout: 12), app.debugDescription)
        return app
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testMuscleAtlasAndPlayback() {
        let app = launch()
        capture("Catalog")
        app.buttons["exercise-squat"].tap()
        let pause = app.buttons["暂停"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["speed"].tap()
        XCTAssertEqual(app.buttons["speed"].value as? String, "0.5×")
        let male = app.segmentedControls.buttons["男"]
        let female = app.segmentedControls.buttons["女"]
        female.tap()
        XCTAssertTrue(female.isSelected)
        XCTAssertTrue(app.buttons["demo-squat-female"].waitForExistence(timeout: 6))
        pause.tap()
        let play = app.buttons["继续播放"]
        XCTAssertTrue(play.waitForExistence(timeout: 3))
        app.sliders.firstMatch.adjust(toNormalizedSliderPosition: 0.25)
        capture("MotionFemale")
        male.tap()
        XCTAssertTrue(app.buttons["demo-squat-male"].waitForExistence(timeout: 6))
        capture("MotionMale")
        play.tap()
        app.segmentedControls.buttons["肌肉图谱"].tap()
        let atlas = app.descendants(matching: .any)["atlas"].firstMatch
        XCTAssertTrue(atlas.waitForExistence(timeout: 6), app.debugDescription)
        capture("Detail")
        let start = atlas.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.5))
        let end = atlas.coordinate(withNormalizedOffset: CGVector(dx: 0.38, dy: 0.5))
        let initial = atlas.screenshot().pngRepresentation
        start.press(forDuration: 0.16, thenDragTo: end)
        XCTAssertNotEqual(atlas.value as? String, "0°")
        XCTAssertNotEqual(initial, atlas.screenshot().pngRepresentation)
        capture("Rotated")
        app.buttons["reset"].tap()
        XCTAssertEqual(atlas.value as? String, "0°")
        app.buttons["放大"].tap()
        capture("Zoomed")
        app.buttons["缩小"].tap()
        app.segmentedControls.buttons["3D 演示"].tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["speed"].value as? String, "0.5×")
    }

    func testMotionOrbitAndZoom() {
        let app = launch()
        app.buttons["exercise-bent-over-row"].tap()
        app.segmentedControls.buttons["男"].tap()
        let model = app.buttons["demo-bent-over-row-male"]
        XCTAssertTrue(model.waitForExistence(timeout: 10), app.debugDescription)
        model.tap()
        XCTAssertTrue(app.buttons["继续播放"].waitForExistence(timeout: 2))
        let slider = app.sliders["演示进度"]
        slider.adjust(toNormalizedSliderPosition: 0)
        slider.adjust(toNormalizedSliderPosition: 0.5)
        let phase = slider.value as? String
        let initialView = model.value as? String
        let original = model.screenshot().pngRepresentation
        capture("RowStart")
        let a = model.coordinate(withNormalizedOffset: CGVector(dx: 0.18, dy: 0.38))
        let b = model.coordinate(withNormalizedOffset: CGVector(dx: 0.64, dy: 0.57))
        a.press(forDuration: 0.1, thenDragTo: b)
        XCTAssertNotEqual(model.value as? String, initialView)
        XCTAssertNotEqual(original, model.screenshot().pngRepresentation)
        XCTAssertEqual(slider.value as? String, phase)
        capture("RowOrbit")
        let orbitView = model.value as? String
        model.pinch(withScale: 1.65, velocity: 3)
        XCTAssertNotEqual(model.value as? String, orbitView)
        capture("RowZoom")
        let zoomed = model.value as? String
        app.segmentedControls.buttons["女"].tap()
        let female = app.buttons["demo-bent-over-row-female"]
        XCTAssertTrue(female.waitForExistence(timeout: 6))
        XCTAssertEqual(female.value as? String, zoomed)
        XCTAssertEqual(slider.value as? String, phase)
        app.buttons["resetMotion"].tap()
        XCTAssertEqual(female.value as? String, initialView)
        capture("RowFemale")
        app.segmentedControls.buttons["男"].tap()
        XCTAssertTrue(model.waitForExistence(timeout: 6))
        let peak = model.screenshot().pngRepresentation
        slider.adjust(toNormalizedSliderPosition: 0)
        XCTAssertNotEqual(peak, model.screenshot().pngRepresentation)
        capture("RowLower")
        app.buttons["继续播放"].tap()
        XCTAssertTrue(app.buttons["暂停"].exists)
    }

    func testLegExtensionMotion() {
        let app = launch()
        app.buttons["腿部"].tap()
        app.buttons["exercise-leg-extension"].tap()
        app.segmentedControls.buttons["男"].tap()
        let machine = app.buttons["demo-leg-extension-male"]
        XCTAssertTrue(machine.waitForExistence(timeout: 6), app.debugDescription)
        app.buttons["暂停"].tap()
        let slider = app.sliders["演示进度"]
        slider.adjust(toNormalizedSliderPosition: 0)
        let flexed = machine.screenshot().pngRepresentation
        capture("ExtensionStart")
        slider.adjust(toNormalizedSliderPosition: 0.5)
        XCTAssertNotEqual(flexed, machine.screenshot().pngRepresentation)
        capture("ExtensionPeak")

        let phase = slider.value as? String
        let center = machine.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.50))
        let side = machine.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.44))
        center.press(forDuration: 0.1, thenDragTo: side)
        capture("ExtensionSide")
        let before = machine.value as? String
        let bottom = machine.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.71))
        let screenPosition = machine.frame.minY
        center.press(forDuration: 0.1, thenDragTo: bottom)
        XCTAssertEqual(screenPosition, machine.frame.minY, accuracy: 1)
        XCTAssertNotEqual(machine.value as? String, before)
        XCTAssertEqual(slider.value as? String, phase)
        capture("ExtensionAbove")
        app.buttons["resetMotion"].tap()
        app.segmentedControls.buttons["女"].tap()
        XCTAssertTrue(app.buttons["demo-leg-extension-female"].waitForExistence(timeout: 6))
        XCTAssertEqual(slider.value as? String, phase)
        capture("ExtensionFemale")
        let female = app.buttons["demo-leg-extension-female"]
        female.pinch(withScale: 1.52, velocity: 2.8)
        capture("ExtensionFemaleClose")
        app.segmentedControls.buttons["男"].tap()
    }

    func testInclinePress() {
        checkLift(region: "胸部", id: "incline-press", title: "Incline")
    }

    func testLatPulldown() {
        checkLift(region: "背部", id: "lat-pulldown", title: "Pulldown")
    }

    func testBarbellCurl() {
        checkLift(region: "手臂", id: "barbell-curl", title: "Barbell")
    }

    private func checkLift(region: String, id: String, title: String) {
        let app = launch()
        app.buttons[region].tap()
        app.buttons["exercise-\(id)"].tap()
        app.segmentedControls.buttons["男"].tap()
        let model = app.buttons["demo-\(id)-male"]
        XCTAssertTrue(model.waitForExistence(timeout: 6))
        app.buttons["暂停"].tap()
        let slider = app.sliders["演示进度"]
        slider.adjust(toNormalizedSliderPosition: 0)
        let start = model.screenshot().pngRepresentation
        capture(title + "Start")
        slider.adjust(toNormalizedSliderPosition: 0.5)
        XCTAssertNotEqual(start, model.screenshot().pngRepresentation)
        capture(title + "Peak")
        app.segmentedControls.buttons["女"].tap()
        let female = app.buttons["demo-\(id)-female"]
        XCTAssertTrue(female.waitForExistence(timeout: 6))
        capture(title + "Female")
        let a = female.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        let b = female.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.58))
        a.press(forDuration: 0.12, thenDragTo: b)
        capture(title + "FemaleAbove")
        app.segmentedControls.buttons["男"].tap()
    }

    func testDumbbellAnimation() {
        let app = launch()
        app.buttons["手臂"].tap()
        app.buttons["exercise-hammer-curl"].tap()
        app.segmentedControls.buttons["女"].tap()
        let model = app.buttons["demo-hammer-curl-female"]
        XCTAssertTrue(model.waitForExistence(timeout: 6))
        let first = model.screenshot().pngRepresentation
        // Only compare the model region, independent of transport UI changes.
        app.buttons["speed"].tap()
        XCTAssertNotEqual(model.screenshot().pngRepresentation, first)
        app.buttons["暂停"].tap()
        app.sliders["演示进度"].adjust(toNormalizedSliderPosition: 0.3)
        capture("HammerFemale")
        app.segmentedControls.buttons["男"].tap()
        XCTAssertTrue(app.buttons["demo-hammer-curl-male"].waitForExistence(timeout: 6))
        capture("HammerMale")
    }

    func testAtlasPickingAndIndex() {
        let app = launch()
        app.buttons["openAtlas"].tap()
        let body = app.descendants(matching: .any)["atlas"].firstMatch
        XCTAssertTrue(body.waitForExistence(timeout: 6), app.debugDescription)
        app.segmentedControls.buttons["男"].tap()
        capture("Atlas")
        // Anchor a tap in the chest using a length in projected body heights.
        let center = body.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.withOffset(CGVector(dx: 0.042 * body.frame.height, dy: -0.242 * body.frame.height)).tap()
        let name = app.staticTexts["muscleName"]
        XCTAssertTrue(name.waitForExistence(timeout: 3), app.debugDescription)
        XCTAssertTrue(name.label.contains("胸大肌"), name.label)
        XCTAssertTrue(app.buttons["related-push-up"].exists)
        capture("AtlasPicked")
        app.buttons["related-push-up"].tap()
        app.segmentedControls.buttons["女"].tap()
        XCTAssertTrue(app.buttons["demo-push-up-female"].waitForExistence(timeout: 4))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["flipAtlas"].waitForExistence(timeout: 4))
        app.buttons["flipAtlas"].tap()
        app.segmentedControls.buttons["女"].tap()
        capture("AtlasBack")
        app.buttons["muscleIndex"].tap()
        app.buttons["muscle-supraspinatus"].tap()
        XCTAssertTrue(app.buttons["related-lateral-raise"].waitForExistence(timeout: 4))
        capture("AtlasSelection")
        app.buttons["related-lateral-raise"].tap()
        XCTAssertTrue(app.buttons["demo-lateral-raise-female"].waitForExistence(timeout: 3))
        app.terminate()
        app.launch()
        app.buttons["exercise-push-up"].tap()
        XCTAssertTrue(app.segmentedControls.buttons["女"].isSelected)
        app.segmentedControls.buttons["男"].tap()
    }

    func testEquipmentCombinedFilters() {
        let app = launch()
        capture("ExpandedCatalog")
        let open = app.buttons["equipmentPicker"]
        open.tap()
        let bench = app.buttons["equipment-平卧推凳"]
        XCTAssertTrue(bench.waitForExistence(timeout: 5))
        capture("EquipmentChoices")
        bench.tap()
        let count = app.staticTexts["matchCount"]
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(Int(count.label.prefix(while: { $0.isNumber })) ?? 0, 2)
        XCTAssertTrue(app.buttons["exercise-flat-press"].exists)
        XCTAssertTrue(app.buttons["exercise-dumbbell-fly"].exists)
        XCTAssertFalse(app.buttons["exercise-incline-press"].exists)
        capture("BenchFilter")

        open.tap()
        app.buttons["equipment-哑铃"].tap()
        app.buttons["胸部"].tap()
        XCTAssertTrue(app.buttons["exercise-flat-press"].exists)
        XCTAssertTrue(app.buttons["exercise-dumbbell-fly"].exists)
        XCTAssertTrue(app.buttons["exercise-incline-press"].exists)
        XCTAssertFalse(app.buttons["exercise-push-up"].exists)
        capture("DumbbellChest")

        let query = app.textFields["search"]
        query.tap()
        query.typeText("xyz")
        XCTAssertTrue(app.staticTexts["没有找到匹配的动作"].waitForExistence(timeout: 3))
        app.buttons["清空搜索"].tap()
        app.buttons["clearEquipment"].tap()
        XCTAssertTrue(app.buttons["exercise-push-up"].waitForExistence(timeout: 4))
        XCTAssertFalse(count.exists)
        XCTAssertFalse(app.buttons["exercise-squat"].exists)
    }

    func testNewEquipmentMotion() {
        let app = launch()
        app.buttons["腿部"].tap()
        app.buttons["equipmentPicker"].tap()
        app.buttons["equipment-倒蹬机"].tap()
        app.buttons["exercise-leg-press"].tap()
        app.segmentedControls.buttons["男"].tap()
        XCTAssertTrue(app.buttons["demo-leg-press-male"].waitForExistence(timeout: 6))
        app.buttons["暂停"].tap()
        let slider = app.sliders["演示进度"]
        slider.adjust(toNormalizedSliderPosition: 0.5)
        capture("LegPressPeak")
        app.segmentedControls.buttons["女"].tap()
        XCTAssertTrue(app.buttons["demo-leg-press-female"].waitForExistence(timeout: 6))
        slider.adjust(toNormalizedSliderPosition: 0)
        capture("LegPressFemale")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["clearEquipment"].waitForExistence(timeout: 4))
        capture("FemalePreview")
        app.buttons["equipmentPicker"].tap()
        app.buttons["equipment-腿弯举机"].tap()
        app.buttons["exercise-leg-curl"].tap()
        XCTAssertTrue(app.buttons["demo-leg-curl-female"].waitForExistence(timeout: 6))
        app.buttons["暂停"].tap()
        app.sliders["演示进度"].adjust(toNormalizedSliderPosition: 0.5)
        capture("LegCurlFemale")
        app.segmentedControls.buttons["男"].tap()
        app.segmentedControls.buttons["肌肉图谱"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["atlas"].firstMatch.waitForExistence(timeout: 4))
        capture("HamstringFocus")
    }

    func testFilterAndSaveAcrossLaunch() {
        let app = launch()
        app.buttons["肩部"].tap()
        XCTAssertFalse(app.buttons["exercise-squat"].exists)
        let bookmark = app.buttons["bookmark-lateral-raise"]
        XCTAssertTrue(bookmark.exists)
        let original = bookmark.label
        if original.hasPrefix("收藏") { bookmark.tap() }

        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["saved"].waitForExistence(timeout: 12))
        app.buttons["saved"].tap()
        XCTAssertTrue(app.buttons["exercise-lateral-raise"].waitForExistence(timeout: 5))
        if original.hasPrefix("收藏") {
            bookmark.tap()
            XCTAssertTrue(app.buttons["exercise-lateral-raise"].waitForNonExistence(timeout: 3))
        }
    }

    func testSearchEmptyResultAndClear() {
        let app = launch()
        let field = app.textFields["search"]
        field.tap()
        field.typeText("xyz")
        XCTAssertTrue(app.staticTexts["没有找到匹配的动作"].waitForExistence(timeout: 4))
        app.buttons["清空搜索"].tap()
        XCTAssertTrue(app.buttons["exercise-push-up"].waitForExistence(timeout: 3))
    }

    func testGearBrowseAndOrbit() {
        let app = launch()
        capture("StartGear")
        app.buttons["openGear"].tap()
        let first = app.buttons["gear-chest-press"]
        XCTAssertTrue(first.waitForExistence(timeout: 6))
        capture("GearCatalog")
        app.buttons["gearCategory-下肢力量"].tap()
        XCTAssertTrue(app.buttons["gear-leg-press"].waitForExistence(timeout: 3))
        capture("LowerBody")
        app.buttons["gearCategory-全部"].tap()
        let search = app.textFields["gearSearch"]
        search.tap()
        search.typeText("stair")
        let result = app.buttons["gear-stairmill"]
        XCTAssertTrue(result.waitForExistence(timeout: 4))
        app.buttons["gearHasLessons"].tap()
        XCTAssertTrue(result.waitForNonExistence(timeout: 3))
        app.buttons["gearHasLessons"].tap()
        XCTAssertTrue(result.waitForExistence(timeout: 4))
        result.tap()
        let model = app.descendants(matching: .any)["demo-gear-stairmill"].firstMatch
        XCTAssertTrue(model.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["speed"].exists)
        XCTAssertFalse(app.sliders["演示进度"].exists)
        capture("Stairmill")
        let initial = model.value as? String
        model.coordinate(withNormalizedOffset: CGVector(dx: 0.70, dy: 0.52))
            .press(forDuration: 0.12, thenDragTo: model.coordinate(withNormalizedOffset: CGVector(dx: 0.36, dy: 0.4)))
        XCTAssertNotEqual(model.value as? String, initial)
        model.pinch(withScale: 1.7, velocity: 1.8)
        capture("StairmillZoom")
        app.buttons["resetMotion"].tap()
        XCTAssertEqual(model.value as? String, initial)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(result.waitForExistence(timeout: 3))
        XCTAssertEqual(search.value as? String, "stair")
    }

    func testGearLesson() {
        let app = launch()
        app.buttons["openGear"].tap()
        app.buttons["gearHasLessons"].tap()
        let press = app.buttons["gear-chest-press"]
        XCTAssertTrue(press.waitForExistence(timeout: 5))
        press.tap()
        XCTAssertTrue(app.descendants(matching: .any)["demo-gear-chest-press"].firstMatch.waitForExistence(timeout: 6))
        capture("ChestMachine")
        let lesson = app.buttons["gearLesson-chest-press"]
        XCTAssertTrue(lesson.waitForExistence(timeout: 4))
        if !lesson.isHittable {
            app.staticTexts["使用前调节"].swipeUp()
        }
        lesson.tap()
        XCTAssertTrue(app.buttons["暂停"].waitForExistence(timeout: 5))
        app.buttons["暂停"].tap()
        app.segmentedControls.buttons["女"].tap()
        XCTAssertTrue(app.buttons["demo-chest-press-female"].waitForExistence(timeout: 5))
        app.sliders["演示进度"].adjust(toNormalizedSliderPosition: 0.5)
        capture("ChestLesson")
        app.segmentedControls.buttons["男"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(lesson.waitForExistence(timeout: 4))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(press.waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["gearHasLessons"].isSelected)
    }

    func testSeatedPairByAlias() {
        let app = launch()
        app.buttons["openGear"].tap()
        let search = app.textFields["gearSearch"]
        search.tap()
        search.typeText("adductor")
        let combo = app.buttons["gear-hip-combo"]
        XCTAssertTrue(combo.waitForExistence(timeout: 5))
        combo.tap()
        let action = app.buttons["gearLesson-hip-abduction"]
        XCTAssertTrue(action.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["gearLesson-hip-adduction"].exists)
        if !action.isHittable { app.staticTexts["使用前调节"].swipeUp() }
        capture("Combo")
        action.tap()
        app.segmentedControls.buttons["男"].tap()
        XCTAssertTrue(app.buttons["demo-hip-abduction-male"].waitForExistence(timeout: 6))
        app.buttons["暂停"].tap()
        app.sliders["演示进度"].adjust(toNormalizedSliderPosition: 0.5)
        capture("AbductionPeak")
        app.segmentedControls.buttons["女"].tap()
        XCTAssertTrue(app.buttons["demo-hip-abduction-female"].waitForExistence(timeout: 6))
        app.segmentedControls.buttons["肌肉图谱"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["atlas"].firstMatch.waitForExistence(timeout: 6))
        capture("AbductionMuscle")
        app.segmentedControls.buttons["男"].tap()
    }

    func testReverseGearLink() {
        let app = launch()
        let query = app.textFields["search"]
        query.tap()
        query.typeText("adductor")
        let action = app.buttons["exercise-hip-adduction"]
        XCTAssertTrue(action.waitForExistence(timeout: 6))
        action.tap()
        XCTAssertTrue(app.buttons["暂停"].waitForExistence(timeout: 6))
        app.buttons["暂停"].tap()
        app.staticTexts["发力提示"].swipeUp()
        let station = app.buttons["linked-hip-combo"]
        XCTAssertTrue(station.waitForExistence(timeout: 4))
        if !station.isHittable { app.staticTexts["动作步骤"].swipeUp() }
        capture("FromLesson")
        station.tap()
        let model = app.descendants(matching: .any)["demo-gear-hip-combo"].firstMatch
        XCTAssertTrue(model.waitForExistence(timeout: 6))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(station.waitForExistence(timeout: 6))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(action.waitForExistence(timeout: 6))
    }
}
