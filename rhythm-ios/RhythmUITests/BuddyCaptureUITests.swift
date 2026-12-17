import XCTest

final class BuddyCaptureUITests: XCTestCase {
    @MainActor
    private func openCapture() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-BuddyUITest"]
        app.launch()
        tap("buddy.type", in: app)
        return app
    }

    @MainActor
    private func tap(_ name: String, in app: XCUIApplication,
                     file: StaticString = #filePath, line: UInt = #line) {
        let control = app.buttons[name].firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 8), name, file: file, line: line)
        control.tap()
    }

    @MainActor
    private func write(_ text: String, in app: XCUIApplication) {
        let field = app.descendants(matching: .any).matching(identifier: "capture.text").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.tap()
        field.typeText(text)
    }

    @MainActor
    private func button(containing text: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    @MainActor
    func testReviewCorrectThenConfirmTwoItems() {
        let app = openCapture()
        write("Read and Walk", in: app)
        tap("capture.preview", in: app)
        tap("capture.item.0", in: app)
        let title = app.textFields["capture.edit.title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        title.tap()
        title.typeText("123")
        tap("capture.edit.done", in: app)
        XCTAssertTrue(button(containing: "123", in: app).waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["capture.item.1"].exists)
        tap("capture.confirm", in: app)
        XCTAssertTrue(app.staticTexts["待安排"].waitForExistence(timeout: 8))
        XCTAssertTrue(button(containing: "123", in: app).exists)
        XCTAssertTrue(button(containing: "Walk", in: app).exists)
    }

    @MainActor
    func testCancellingPreviewDoesNotSaveAndDirectInboxAddsJustOne() {
        let app = openCapture()
        write("Write and Draw", in: app)
        tap("capture.preview", in: app)
        tap("capture.restart", in: app)
        tap("capture.inbox", in: app)
        XCTAssertTrue(app.staticTexts["待安排"].waitForExistence(timeout: 8))
        XCTAssertTrue(button(containing: "Write and Draw", in: app).exists)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Write'")).count, 1)
    }

    @MainActor
    func testScheduledItemOpensCalendarAfterConfirmation() {
        let app = openCapture()
        write("Read tomorrow", in: app)
        tap("capture.preview", in: app)
        tap("capture.confirm", in: app)
        XCTAssertTrue(app.buttons["calendar.add"].waitForExistence(timeout: 8))
    }

    @MainActor
    func testTwoOverlappingRequestsMustBeReviewedAfterMoving() {
        let app = openCapture()
        write("Read tomorrow and Walk tomorrow", in: app)
        tap("capture.preview", in: app)
        tap("capture.confirm", in: app)
        tap("capture.conflict.accept", in: app)
        XCTAssertTrue(app.buttons["capture.item.1"].waitForExistence(timeout: 8))
        tap("capture.confirm", in: app)
        XCTAssertTrue(app.buttons["calendar.add"].waitForExistence(timeout: 8))
    }

    @MainActor
    func testUnclearDelayAsksForTargetAndProtectsFixedEntries() {
        let app = openCapture()
        tap("capture.delay", in: app)
        XCTAssertTrue(app.staticTexts["确认对象"].waitForExistence(timeout: 8))
        XCTAssertTrue(button(containing: "整理面试笔记", in: app).exists)
        XCTAssertFalse(button(containing: "产品周会", in: app).exists)
        tap("capture.back", in: app)
        XCTAssertTrue(app.buttons["capture.preview"].waitForExistence(timeout: 8))
    }
}
