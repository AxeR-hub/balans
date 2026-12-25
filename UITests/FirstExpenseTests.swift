import XCTest

final class FirstExpenseTests: XCTestCase {
    @MainActor
    func testExpenseSurvivesRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments.append("-testImportQueue")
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
        waitForBalance(balance, "100,00 BYN")
        tapWhenReady(app.buttons["addExpense"])
        tapWhenReady(field)
        field.typeText("80,50")
        tapWhenReady(save)
        waitForBalance(balance, "19,50 BYN")

        app.terminate()
        app.launch()
        let tabs = app.tabBars.buttons
        tapWhenReady(tabs["Обзор"])
        waitForBalance(balance, "19,50 BYN")
        tapWhenReady(tabs["Операции"])
        let expense = app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS %@", "Расход")
        ).firstMatch
        XCTAssertTrue(expense.waitForExistence(timeout: 10))
        tapWhenReady(tabs["Аналитика"])
        waitForBalance(app.staticTexts["monthlyExpense"], "80,50 BYN")
        tapWhenReady(tabs["Цели"])
        tapWhenReady(tabs["Ещё"])
        tapWhenReady(app.buttons["demoImport"])
        tapWhenReady(app.buttons["reviewImport"])
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "8,50")
        XCTAssertEqual(app.textFields["note"].value as? String, "TEST MARKET")
        tapWhenReady(app.buttons["Отмена"])
        tapWhenReady(tabs["Обзор"])
        waitForBalance(balance, "19,50 BYN")

        // BAL-005: two independent arrivals before reviewing either one.
        tapWhenReady(tabs["Ещё"])
        tapWhenReady(app.buttons["demoImport"])
        tapWhenReady(app.buttons["secondImport"])
        let review = app.buttons["reviewImport"]
        let two = expectation(for: NSPredicate(format: "label CONTAINS %@", "(2)"),
                              evaluatedWith: review)
        wait(for: [two], timeout: 10)
        app.terminate()
        app.launchArguments.append("-testQueueCleanupFailure")
        app.launch()
        app.launchArguments.removeAll { $0 == "-testQueueCleanupFailure" }
        waitForBalance(balance, "19,50 BYN")
        tapWhenReady(review)
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "8,50")
        tapWhenReady(save)
        XCTAssertTrue(app.staticTexts["cleanupNotice"].waitForExistence(timeout: 10))
        tapWhenReady(app.buttons["Завершить"])
        waitForBalance(balance, "11,00 BYN")
        app.terminate()
        app.launch()
        tapWhenReady(review)
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "12,30")
        XCTAssertEqual(app.textFields["note"].value as? String, "TEST CAFE")
        tapWhenReady(app.buttons["Отмена"])
        let removed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: review)
        wait(for: [removed], timeout: 10)
        waitForBalance(balance, "11,00 BYN")
    }

    @MainActor
    private func tapWhenReady(_ element: XCUIElement) {
        let ready = NSPredicate { object, _ in
            guard let item = object as? XCUIElement else { return false }
            return item.exists && item.isHittable && item.isEnabled
        }
        let condition = expectation(for: ready, evaluatedWith: element)
        wait(for: [condition], timeout: 15)
        element.tap()
    }

    @MainActor
    private func waitForBalance(_ element: XCUIElement, _ value: String) {
        let matches = NSPredicate(format: "exists == true AND label == %@", value)
        let condition = expectation(for: matches, evaluatedWith: element)
        wait(for: [condition], timeout: 10)
    }
}
