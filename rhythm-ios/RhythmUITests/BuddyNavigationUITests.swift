import XCTest

@MainActor
final class BuddyNavigationUITests: XCTestCase {
    private func tap(_ id: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 7), id, file: file, line: line)
        button.tap()
    }

    func testTaskListDoesNotMixInCalendarEvents() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-BuddyUITest"]
        app.launch()
        tap("buddy.tasks", in: app)
        let task = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "整理面试笔记")).firstMatch
        let meeting = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "产品周会")).firstMatch
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        XCTAssertFalse(meeting.exists)
        tap("tasks.filter.inbox", in: app)
        XCTAssertFalse(task.exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "取快递")).firstMatch.exists)
        tap("buddy.calendar", in: app)
        tap("calendar.scope.event", in: app)
        tap("calendar.search", in: app)
        XCTAssertTrue(meeting.waitForExistence(timeout: 5))
        XCTAssertFalse(task.exists)
    }
}
