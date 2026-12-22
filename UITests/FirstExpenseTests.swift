import XCTest

final class FirstExpenseTests: XCTestCase {
    @MainActor
    func testExpenseSurvivesRelaunch() {
        let app = XCUIApplication()
        app.launch()
        let field = app.textFields["amount"]
        let save = app.buttons["save"]
        let balance = app.staticTexts["balance"]
        // Run only on a fresh simulator. Never mutate an existing account.
        guard field.waitForExistence(timeout: 15), !balance.exists,
              save.label == "Создать счёт" else {
            XCTFail("Expected a clean installation")
            return
        }
        field.tap()
        field.typeText("100")
        save.tap()
        XCTAssertTrue(balance.waitForExistence(timeout: 5))
        XCTAssertEqual(balance.label, "100,00 BYN")
        field.tap()
        field.typeText("80,50")
        save.tap()
        let updated = NSPredicate(format: "label == %@", "19,50 BYN")
        let change = expectation(for: updated, evaluatedWith: balance)
        wait(for: [change], timeout: 5)
        app.terminate()
        app.launch()
        XCTAssertTrue(balance.waitForExistence(timeout: 10))
        XCTAssertEqual(balance.label, "19,50 BYN")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Расход")).firstMatch.exists)
    }
}
