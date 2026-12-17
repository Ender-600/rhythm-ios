#if targetEnvironment(simulator)
import Foundation
import Testing
@testable import Rhythm

/// Opt in explicitly. Each case makes one request through the configured local backend.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["RHYTHM_LIVE_GPT"] == "1"))
struct LiveInterviewTests {
    @Test(arguments: [
        ("明天早上10:00到11:00有一场面试", 1, 10),
        ("明晚12点到凌晨1点有一场面试", 2, 0)
    ])
    func compareParserRoutes(sentence: String, days: Int, hour: Int) async throws {
        try #require(["localhost", "127.0.0.1", "::1"].contains(AppConfig.apiBaseURL.host ?? ""))
        let calendar = Calendar.current
        let day = try #require(calendar.date(byAdding: .day, value: days, to: Date()))
        let expected = try #require(calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day))
        let online = LLMService()
        // Keep the real server running while exercising the same catch path as a refused connection.
        let offline = LLMService(baseURL: URL(string: "http://127.0.0.1:1")!)
        let remote = await online.parseIntents(from: sentence)
        let local = await offline.parseIntents(from: sentence)

        #expect(online.lastError == nil, "Online error: \(String(describing: online.lastError))")
        #expect(remote.source == .llm)
        #expect(local.source == .device)
        for result in [remote, local] {
            checkPreview(result, input: sentence, expected: expected)
        }
        // Both automatic fallback and manual local mode produce .device.
        guard case .networkError = offline.lastError else {
            Issue.record("Expected a network failure to trigger device parsing")
            return
        }
    }

    private func checkPreview(_ result: VoiceIntentResult, input: String, expected: Date) {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = .current
        let label = "[Interview] \(input) \(result.source?.rawValue ?? "unknown")"
        let drafts = BuddyCaptureDraft.prepare(result, tasks: [])
        if drafts.isEmpty { print("\(label) no draft") }
        for draft in drafts {
            if let action = draft.action {
                let slot = draft.intent?.parameters?.newSchedule
                let start = slot?.start.map(formatter.string) ?? "nil"
                let end = slot?.end.map(formatter.string) ?? "nil"
                print("\(label) \(action.rawValue) targetMatched=\(draft.targetID != nil) newSlot=\(start) – \(end)")
                continue
            }
            let start = draft.start.map(formatter.string) ?? "nil"
            let end = draft.end.map(formatter.string) ?? "nil"
            print("\(label) create \(draft.itemType.rawValue) " +
                  "\(draft.movePolicy.rawValue) \(start) – \(end) minutes=\(draft.minutes) " +
                  "explicit=\(draft.durationIsExplicit) confirm=\(draft.needsConfirmation)")
        }
        guard drafts.count == 1, let item = drafts.first, item.action == nil else {
            Issue.record("\(label) expected one new interview, got \(result.createIntents.count) creations and \(result.updateIntents.count) updates")
            return
        }
        #expect(item.itemType == .event && item.isInterview && item.movePolicy == .fixed, "\(label)")
        #expect(item.start == expected, "\(label) expected \(formatter.string(from: expected))")
        #expect(item.minutes == 60 && item.durationIsExplicit, "\(label) expected an explicit hour")
    }
}
#endif
