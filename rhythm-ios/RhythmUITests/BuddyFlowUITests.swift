import XCTest

@MainActor
final class BuddyFlowUITests: XCTestCase {
    private func launch(firstRun: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-BuddyUITest"] + (firstRun ? ["-FirstRun"] : [])
        app.launch()
        return app
    }

    private func tap(_ button: String, _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let target = app.buttons[button].firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: 6), button, file: file, line: line)
        target.tap()
    }

    func testFirstRunCanSkipPermissionsAndAccessCalendar() {
        let app = launch(firstRun: true)
        tap("buddy.begin", app)
        tap("buddy.skip", app)
        tap("buddy.calendar", app)
        XCTAssertTrue(app.buttons["calendar.views"].waitForExistence(timeout: 5))
    }

    func testSaveAndReopenNoteFromConversation() {
        let app = launch()
        tap("超顺利", app)
        XCTAssertTrue(app.staticTexts["buddy.positiveReply"].waitForExistence(timeout: 5))
        tap("记下这一刻", app)
        let input = app.descendants(matching: .any).matching(identifier: "buddy.note.text").firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 6))
        input.tap()
        input.typeText("Walk by the river")
        tap("保存到记忆", app)
        tap("打开我的记忆", app)
        let note = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Walk by the river")).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 6))
        note.tap()
        XCTAssertTrue(app.buttons["预览今天的安排"].waitForExistence(timeout: 6))
    }

    func testPreferencesAndQuietHome() {
        let app = launch()
        tap("buddy.settings", app)
        tap("可安排时段", app)
        tap("保存时段", app)
        tap("关闭提示", app)
        let toggle = app.switches.matching(NSPredicate(format: "label CONTAINS %@", "今天先别问我")).firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 6))
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        tap("回到首页", app)
        XCTAssertTrue(app.buttons["翻翻记忆"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["超顺利"].exists)
    }

    func testConversationKeepsTaskAssociationAndOnlySavesWhenAsked() {
        let app = launch()
        tap("buddy.invitation", app)
        XCTAssertTrue(app.buttons["超顺利"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["buddy.positiveReply"].exists)
        let field = app.descendants(matching: .any).matching(identifier: "capture.text").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("A private thought")
        tap("capture.preview", app)
        XCTAssertTrue(app.staticTexts["chat.user"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["capture.confirm"].exists)
        tap("chat.link", app)
        let link = app.buttons["chat.link"].firstMatch
        XCTAssertTrue(link.wait(for: \.label, toEqual: "打开我的记忆", timeout: 6))
        tap("chat.link", app)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "A private thought")).firstMatch.waitForExistence(timeout: 5))
    }
}
