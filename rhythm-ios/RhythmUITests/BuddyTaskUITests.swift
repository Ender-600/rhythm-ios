import XCTest

final class BuddyTaskUITests: XCTestCase {
    @MainActor
    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        guard element.exists || element.waitForExistence(timeout: 6),
              element.isHittable || element.wait(for: \.isHittable, toEqual: true, timeout: 4) else {
            XCTFail("Expected a hittable \(element)", file: file, line: line)
            return
        }
        element.tap()
    }

    @MainActor
    private func launch() -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-BuddyUITest"]
        app.launch()
        return app
    }

    @MainActor
    private func openNextTask() -> XCUIApplication {
        let app = launch()
        let ticket = app.buttons["buddy.ticket"]
        if ticket.waitForExistence(timeout: 6), !ticket.isHittable { app.swipeUp() }
        tap(ticket)
        XCTAssertTrue(app.staticTexts["整理面试笔记"].waitForExistence(timeout: 5))
        return app
    }

    @MainActor
    func testEditTask() {
        let app = openNextTask()
        tap(app.buttons["task.edit"])
        let field = app.textFields["task.name"]
        tap(field)
        field.typeText("Review")
        tap(app.buttons["task.save"])
        XCTAssertTrue(app.buttons["task.focus"].waitForExistence(timeout: 5))
        let updated = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Review")).firstMatch
        XCTAssertTrue(updated.waitForExistence(timeout: 5))
    }

    @MainActor
    func testPauseResumeAndCompleteEarly() {
        let app = openNextTask()
        tap(app.buttons["task.focus"])
        tap(app.buttons["focus.pause"])
        XCTAssertTrue(app.staticTexts["剩余专注时间"].waitForExistence(timeout: 5))
        tap(app.buttons["focus.resume"])
        tap(app.buttons["我做完了"])
        tap(app.buttons["增加五分钟"])
        tap(app.buttons["focus.finish"])
        let completion = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "已完成 ·")).firstMatch
        XCTAssertTrue(completion.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["calendar.views"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testRemoveAndUndoTask() {
        let app = openNextTask()
        tap(app.buttons["task.edit"])
        tap(app.buttons["删除任务"])
        tap(app.buttons["确认删除"])
        tap(app.buttons["撤销"])
        XCTAssertTrue(app.staticTexts["已恢复日程"].waitForExistence(timeout: 5))
        tap(app.buttons["关闭提示"])
        tap(app.buttons["calendar.home"])
        tap(app.buttons["buddy.ticket"])
        XCTAssertTrue(app.staticTexts["整理面试笔记"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testConflictingSnoozeProtectsMeetingAndCanBeUndone() {
        let app = openNextTask()
        tap(app.buttons["晚点再做"])
        // The fixture's fixed meeting starts one hour after the task, even across midnight.
        tap(app.buttons["task.postpone.60"])
        XCTAssertTrue(app.staticTexts["产品周会"].waitForExistence(timeout: 5))
        tap(app.buttons["task.alternative"])
        tap(app.buttons["撤销调整"])
        XCTAssertTrue(app.staticTexts["已撤销调整"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["calendar.views"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSearchSeparatesTasksAndEventsAndOpensTheEvent() {
        let app = launch()
        tap(app.buttons["buddy.inbox"])
        tap(app.buttons["inbox.search"])
        let picker = app.segmentedControls.firstMatch
        let task = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "整理面试笔记")).firstMatch
        let event = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "产品周会")).firstMatch
        tap(picker.buttons["任务"])
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        XCTAssertFalse(event.exists)
        tap(picker.buttons["活动"])
        XCTAssertTrue(event.waitForExistence(timeout: 5))
        XCTAssertFalse(task.exists)
        tap(event)
        XCTAssertTrue(app.buttons["calendar.cancelEvent"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["task.focus"].exists)
    }

    @MainActor
    func testScheduleFromInboxAndUndo() {
        let app = launch()
        tap(app.buttons["buddy.inbox"])
        let schedules = app.buttons.matching(identifier: "inbox.schedule")
        tap(schedules.firstMatch)
        tap(app.buttons["task.confirm"])
        tap(app.buttons["撤销调整"])
        XCTAssertTrue(schedules.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(schedules.count, 2)
    }
}
