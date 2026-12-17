import Foundation
import Testing
@testable import Rhythm

@MainActor
struct ShortcutLocalizationTests {
    @Test(arguments: [
        ("zh-Hans", "用 ${applicationName} 记一件事", "用 ${applicationName} 开始语音记录", "语音记录"),
        ("zh-Hant", "用 ${applicationName} 記一件事", "用 ${applicationName} 開始語音記錄", "語音記錄"),
        ("en", "Add task with ${applicationName}", "Quick add in ${applicationName}", "Quick Add")
    ])
    func voiceShortcutIsPackaged(_ language: String, _ first: String, _ second: String, _ label: String) throws {
        let directory = try #require(Bundle.main.url(forResource: language, withExtension: "lproj"))
        let localized = try #require(Bundle(url: directory))
        #expect(localized.localizedString(forKey: "Quick Add", value: nil, table: nil) == label)
        if language != "en" {
            #expect(localized.localizedString(forKey: QuickAddIntent.title.key, value: nil, table: nil) == label)
        }

        // Each compiled phrase set is keyed by its first English phrase.
        let data = try Data(contentsOf: directory.appendingPathComponent("AppShortcuts.strings"))
        let phrases = try PropertyListDecoder().decode([String: String].self, from: data)
        let voice = phrases.filter { $0.key.contains("Add task with ${applicationName}") }.values
        #expect(voice.contains(first))
        #expect(voice.contains(second))
        #expect(phrases.values.allSatisfy { $0.components(separatedBy: "${applicationName}").count == 2 })
    }
}
