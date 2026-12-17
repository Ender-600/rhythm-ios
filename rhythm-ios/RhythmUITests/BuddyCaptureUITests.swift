import XCTest

final class BuddyCaptureUITests: XCTestCase {
    @MainActor
    private func openCapture() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-BuddyUITest"]
        app.launch()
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
        tap("chat.link", in: app)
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
        tap("chat.link", in: app)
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
        tap("chat.link", in: app)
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
        tap("chat.link", in: app)
        XCTAssertTrue(app.buttons["calendar.add"].waitForExistence(timeout: 8))
    }

    @MainActor
    func testMessagesAndUnconfirmedDraftSurviveSwitchingTabs() {
        let app = openCapture()
        write("Hello", in: app)
        tap("capture.preview", in: app)
        XCTAssertTrue(app.staticTexts["chat.buddy"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["chat.user"].label, "Hello")
        XCTAssertFalse(app.buttons["capture.confirm"].exists)

        write("Write report", in: app)
        tap("收起键盘", in: app)
        tap("buddy.tasks", in: app)
        tap("buddy.chat", in: app)
        let field = app.descendants(matching: .any).matching(identifier: "capture.text").firstMatch
        XCTAssertEqual(field.value as? String, "Write report")
        tap("capture.preview", in: app)
        XCTAssertTrue(app.buttons["capture.confirm"].waitForExistence(timeout: 5))
        tap("buddy.calendar", in: app)
        tap("buddy.chat", in: app)
        tap("capture.confirm", in: app)
        XCTAssertTrue(app.buttons["chat.link"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts.matching(identifier: "chat.user").count, 2)
        tap("chat.link", in: app)
        XCTAssertTrue(button(containing: "Write report", in: app).waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Write report'")).count, 1)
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

    @MainActor
    func testEventAndFixedTaskCanBeReviewedSeparately() {
        let app = openCapture()
        write("Interview tomorrow at 3pm and Write report tomorrow at 5pm", in: app)
        tap("capture.preview", in: app)
        let interview = app.buttons["capture.item.0"]
        XCTAssertTrue(interview.waitForExistence(timeout: 8))
        XCTAssertTrue(interview.label.contains("活动"))
        XCTAssertTrue(interview.label.contains("固定时间"))
        XCTAssertTrue(app.buttons["capture.item.1"].label.contains("任务"))
        tap("capture.item.0", in: app)
        tap("capture.type.task", in: app)
        tap("capture.edit.done", in: app)
        XCTAssertTrue(interview.waitForExistence(timeout: 8))
        XCTAssertTrue(interview.label.contains("任务"))
        tap("capture.confirm", in: app)
        tap("chat.link", in: app)
        XCTAssertTrue(app.buttons["calendar.add"].waitForExistence(timeout: 8))
    }

    @MainActor
    func testAmbiguousCaptureRequiresUserChoiceAndAnEventNeedsTime() {
        let app = openCapture()
        write("Alex", in: app)
        tap("capture.preview", in: app)
        tap("capture.confirm", in: app)
        let done = app.buttons["capture.edit.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 8))
        XCTAssertFalse(done.isEnabled)
        tap("capture.type.event", in: app)
        XCTAssertFalse(done.isEnabled)
        tap("capture.event.schedule", in: app)
        XCTAssertTrue(done.isEnabled)
        tap("capture.edit.done", in: app)
        XCTAssertTrue(button(containing: "活动", in: app).waitForExistence(timeout: 8))
    }
}
