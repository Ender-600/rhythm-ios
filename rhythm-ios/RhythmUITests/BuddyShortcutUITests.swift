import XCTest

@MainActor
final class BuddyShortcutUITests: XCTestCase {
    private let shortcut = "test.voiceShortcut"
    private let transcript = "明天看书半小时"

    private func launch(_ arguments: String...) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-BuddyUITest", "-StubVoice"] + arguments
        app.launch()
        return app
    }

    private func tap(_ name: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.exists || button.waitForExistence(timeout: 6), name, file: file, line: line)
        XCTAssertTrue(button.isHittable || button.wait(for: \.isHittable, toEqual: true, timeout: 5),
                      name, file: file, line: line)
        button.tap()
    }

    private func assertListening(_ app: XCUIApplication, starts: Int, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts[transcript].waitForExistence(timeout: 6), file: file, line: line)
        XCTAssertTrue(app.buttons["说好了"].isEnabled, file: file, line: line)
        XCTAssertEqual(app.buttons[shortcut].value as? String, String(starts), file: file, line: line)
    }

    func testColdVoiceShortcutCoalescesRepeatsAndProtectsReview() {
        let app = launch("-VoiceShortcut")
        assertListening(app, starts: 1)
        tap(shortcut, in: app)
        tap(shortcut, in: app)
        assertListening(app, starts: 1)

        tap("说好了", in: app)
        let edited = app.descendants(matching: .any).matching(identifier: "capture.text").firstMatch
        XCTAssertTrue(edited.waitForExistence(timeout: 6))
        XCTAssertEqual(edited.value as? String, transcript)
        XCTAssertFalse(app.buttons["capture.confirm"].exists)
        tap("capture.preview", in: app)
        XCTAssertTrue(app.buttons["capture.confirm"].waitForExistence(timeout: 6))
        tap(shortcut, in: app)
        XCTAssertTrue(app.buttons["capture.confirm"].exists)
        XCTAssertEqual(app.buttons[shortcut].value as? String, "1")
        tap("关闭提示", in: app)
        tap("capture.restart", in: app)
        XCTAssertTrue(app.buttons["capture.preview"].waitForExistence(timeout: 6))
        tap(shortcut, in: app)
        assertListening(app, starts: 2)
    }

    func testTitleDraftSurvivesSwitchToKeyboardAndBackgroundInterruption() {
        let app = launch("-TitleShortcut")
        let field = app.descendants(matching: .any).matching(identifier: "capture.text").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        XCTAssertEqual(field.value as? String, "周五写报告")
        XCTAssertEqual(app.buttons[shortcut].value as? String, "0")

        tap(shortcut, in: app)
        assertListening(app, starts: 1)
        tap("切换键盘", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        XCTAssertEqual(field.value as? String, "周五写报告\n" + transcript)
        tap(shortcut, in: app)
        assertListening(app, starts: 2)

        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.buttons["再说一次"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons[shortcut].value as? String, "2")
        let interruptedDraft = field.value as? String
        XCTAssertEqual(interruptedDraft, ["周五写报告", transcript, transcript].joined(separator: "\n"))
        tap(shortcut, in: app)
        assertListening(app, starts: 3)
        tap("取消", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        XCTAssertEqual(field.value as? String, interruptedDraft)
        XCTAssertTrue(app.buttons["buddy.tasks"].waitForExistence(timeout: 6))
    }

    func testVoiceOffNeverStartsRecordingAndOffersKeyboard() {
        let app = launch("-FirstRun", "-VoiceShortcut", "-VoiceOff")
        XCTAssertTrue(app.buttons["前往语音设置"].waitForExistence(timeout: 6))
        tap(shortcut, in: app)
        tap("改用键盘", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["capture.text"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons[shortcut].value as? String, "0")
        tap("capture.back", in: app)
        XCTAssertTrue(app.buttons["buddy.begin"].waitForExistence(timeout: 6))
    }

    func testWarmShortcutAndHomeMicrophoneShareOneSession() {
        let app = launch()
        tap("buddy.voice", in: app)
        XCTAssertTrue(app.buttons["buddy.tasks"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["buddy.memory"].exists)
        XCTAssertFalse(app.staticTexts["语音记录"].exists)
        assertListening(app, starts: 1)
        tap(shortcut, in: app)
        assertListening(app, starts: 1)
        tap("取消", in: app)
        XCTAssertTrue(app.buttons["buddy.chat"].waitForExistence(timeout: 6))
        tap(shortcut, in: app)
        assertListening(app, starts: 2)
    }

    func testLeavingTheChatPausesDictationAndKeepsTheTranscript() {
        let app = launch()
        tap("buddy.voice", in: app)
        assertListening(app, starts: 1)
        tap("buddy.tasks", in: app)
        XCTAssertTrue(app.buttons["tasks.filter.inbox"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons.matching(identifier: "buddy.chat").count, 1)
        XCTAssertFalse(app.buttons["buddy.voice"].exists)
        tap("buddy.chat", in: app)
        XCTAssertTrue(app.buttons["再说一次"].waitForExistence(timeout: 6))
        let field = app.descendants(matching: .any).matching(identifier: "capture.text").firstMatch
        XCTAssertEqual(field.value as? String, transcript)
        XCTAssertFalse(app.buttons["说好了"].exists)
        XCTAssertFalse(app.buttons["capture.confirm"].exists)
        XCTAssertEqual(app.buttons[shortcut].value as? String, "1")
        tap("再说一次", in: app)
        assertListening(app, starts: 2)
    }

    func testEnablingVoiceInSettingsWaitsForAnExplicitTrigger() {
        let app = launch("-VoiceShortcut", "-VoiceOff")
        tap("前往语音设置", in: app)
        let voice = app.switches.matching(NSPredicate(format: "label CONTAINS %@", "用 Rhythm 记一件事")).firstMatch
        XCTAssertTrue(voice.waitForExistence(timeout: 6))
        voice.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        tap("完成", in: app)
        XCTAssertTrue(app.buttons["再说一次"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons[shortcut].value as? String, "0")
        tap(shortcut, in: app)
        assertListening(app, starts: 1)
    }
}
