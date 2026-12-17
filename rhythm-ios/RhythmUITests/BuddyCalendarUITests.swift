import XCTest

final class BuddyCalendarUITests: XCTestCase {
    @MainActor
    private func launchCalendar() -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-BuddyUITest"]
        app.launch()
        tap(app.buttons["buddy.calendar"])
        XCTAssertTrue(app.buttons["calendar.views"].waitForExistence(timeout: 6))
        return app
    }

    @MainActor
    private func tap(_ target: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        guard target.exists || target.waitForExistence(timeout: 7),
              target.isHittable || target.wait(for: \.isHittable, toEqual: true, timeout: 5) else {
            XCTFail("Expected a hittable \(target)", file: file, line: line)
            return
        }
        target.tap()
    }

    @MainActor
    func testNativeCalendarViewChanges() {
        let app = launchCalendar()
        let today = Calendar(identifier: .gregorian).dateComponents([.day, .month], from: Date())
        let date = app.buttons["calendar.date.\(today.day!)"]
        func snapshot(_ name: String) {
            let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            image.name = name
            image.lifetime = .keepAlways
            add(image)
        }
        func choose(_ mode: String) {
            tap(app.buttons["calendar.views"])
            tap(app.buttons["calendar.mode." + mode])
        }

        tap(app.buttons["calendar.back"])
        tap(app.buttons["calendar.month.\(today.month!)"])
        choose("compact")
        choose("details")
        choose("monthList")
        tap(date)
        choose("stacked")
        if !date.wait(for: \.isHittable, toEqual: true, timeout: 2) {
            let roll = app.scrollViews.firstMatch
            if roll.exists && date.exists && date.frame.maxY > roll.frame.maxY {
                roll.swipeUp(velocity: .slow)
            }
        }
        XCTAssertTrue(date.label.contains("\(today.month!) 月 \(today.day!) 日"))
        tap(date)
        choose("multi")
        XCTAssertTrue(app.buttons["calendar.views"].waitForExistence(timeout: 5))
        let interview = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "产品经理面试")).firstMatch
        // Near midnight the fixture's preceding event is on a different day.
        if Calendar.current.component(.hour, from: Date()) >= 2 {
            XCTAssertTrue(interview.wait(for: \.isHittable, toEqual: true, timeout: 5))
        }
        snapshot("calendar-multi")
        choose("agenda")
        choose("single")
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.buttons["calendar.weekBack"].waitForExistence(timeout: 6))
        let bounds = app.windows.firstMatch.frame
        XCTAssertGreaterThan(bounds.width, bounds.height)
        XCTAssertTrue(app.buttons["calendar.add"].wait(for: \.isHittable, toEqual: true, timeout: 5))
        snapshot("calendar-week")
        XCUIDevice.shared.orientation = .portrait
        tap(app.buttons["calendar.back"])
        tap(app.buttons["calendar.home"])
        XCTAssertTrue(app.buttons["buddy.calendar"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testCreateAndEditCalendarEntry() {
        let app = launchCalendar()
        let title = "RhythmBoard"
        func findEntry(_ value: String) {
            tap(app.buttons["calendar.search"])
            let field = app.textFields["calendar.searchField"]
            tap(field)
            field.typeText(value)
            let result = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
            tap(result)
        }

        tap(app.buttons["calendar.add"])
        let field = app.textFields["calendar.title"]
        tap(field)
        field.typeText(title)
        tap(app.buttons["calendar.save"])
        findEntry(title)
        tap(app.buttons["calendar.edit"])
        let location = app.textFields["calendar.location"]
        XCTAssertTrue(location.waitForExistence(timeout: 6))
        if !location.isHittable {
            let form = app.scrollViews.containing(.textField, identifier: "calendar.location").firstMatch
            if form.exists { form.swipeUp() }
        }
        tap(location)
        location.typeText("LakePark")
        tap(app.buttons["calendar.save"])
        findEntry("LakePark")
        XCTAssertTrue(app.staticTexts["LakePark"].waitForExistence(timeout: 5))
        tap(app.buttons["calendar.closeEvent"])
        tap(app.buttons["calendar.home"])
        XCTAssertTrue(app.buttons["buddy.calendar"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testLocalEventCancellationAttendanceAndCorrection() {
        let app = launchCalendar()
        tap(app.buttons["calendar.add"])
        // A local all-day event has already started, regardless of the time the test runs.
        let allDay = app.switches["calendar.allDay"].firstMatch
        XCTAssertTrue(allDay.waitForExistence(timeout: 6))
        allDay.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        let field = app.textFields["calendar.title"]
        tap(field)
        field.typeText("AttendanceDemo")
        tap(app.buttons["calendar.save"])
        tap(app.buttons["calendar.search"])
        let search = app.textFields["calendar.searchField"]
        tap(search)
        search.typeText("AttendanceDemo")
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "AttendanceDemo")).firstMatch)
        tap(app.buttons["calendar.cancelEvent"])
        tap(app.alerts.buttons["确认取消"])
        let status = app.staticTexts["calendar.eventStatus"]
        XCTAssertTrue(status.wait(for: \.label, toEqual: "已取消", timeout: 5))
        XCTAssertFalse(app.buttons["calendar.edit"].exists)
        tap(app.buttons["calendar.restoreEvent"])
        tap(app.buttons["calendar.attend"])
        XCTAssertTrue(status.wait(for: \.label, toEqual: "已参加", timeout: 5))
        XCTAssertFalse(app.buttons["calendar.edit"].exists)
        tap(app.buttons["calendar.restoreEvent"])
        XCTAssertTrue(app.buttons["calendar.edit"].waitForExistence(timeout: 5))
    }
}
