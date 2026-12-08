import XCTest

final class WorkbenchUITests: XCTestCase {
    @MainActor
    func testDriveEditFreezeAndRestoreEnergy() {
        let app = XCUIApplication()
        continueAfterFailure = false
        app.launch()

        let energy = app.staticTexts["workbench.value.energy"]
        let distance = app.staticTexts["workbench.value.distance"]
        XCTAssertTrue(energy.waitForExistence(timeout: 10))
        XCTAssertEqual(energy.label, "100")
        XCTAssertEqual(distance.label, "0")

        app.buttons["Drive"].tap()
        XCTAssertEqual(energy.label, "90")
        XCTAssertEqual(distance.label, "20")

        let input = app.textFields["workbench.newValue"]
        input.tap()
        input.typeText("80\n")
        XCTAssertEqual(energy.label, "80")

        app.buttons["Freeze"].tap()
        XCTAssertTrue(app.buttons["Unfreeze"].exists)
        app.buttons["Drive"].tap()
        XCTAssertEqual(energy.label, "80")
        XCTAssertEqual(distance.label, "40")

        app.buttons["Undo"].tap()
        XCTAssertTrue(app.buttons["Freeze"].exists)
        app.buttons["Undo"].tap()
        XCTAssertEqual(energy.label, "90")
        XCTAssertEqual(distance.label, "40")
    }
}
