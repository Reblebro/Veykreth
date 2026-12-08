import XCTest

final class LiveInspectorUITests: XCTestCase {
    @MainActor
    func testInspectorEditsGameWalletAndNoticesGameChange() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        let wallet = app.staticTexts["fixture.coins"]
        let live = app.staticTexts["veykreth-inspector.live"]
        XCTAssertTrue(wallet.waitForExistence(timeout: 12))
        waitForValue(live, "20")
        XCTAssertEqual(wallet.label, "20")

        let input = app.textFields["veykreth-inspector.input"]
        input.tap()
        let erase = String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2)
        input.typeText(erase + "75\n")
        waitForValue(wallet, "75")
        waitForValue(live, "75")

        app.buttons["fixture.award"].tap()
        waitForValue(wallet, "80")
        waitForValue(live, "80")
        XCTAssertTrue(app.staticTexts["veykreth-inspector.stale"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Apply"].isEnabled)

        app.buttons["Reload live value"].tap()
        input.tap()
        input.typeText(erase + "90\n")
        waitForValue(wallet, "90")
        app.buttons["Undo my last edit"].tap()
        waitForValue(wallet, "80")
    }

    @MainActor
    private func waitForValue(_ element: XCUIElement, _ value: String) {
        let match = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", value), object: element
        )
        XCTAssertEqual(XCTWaiter.wait(for: [match], timeout: 10), .completed)
    }
}
