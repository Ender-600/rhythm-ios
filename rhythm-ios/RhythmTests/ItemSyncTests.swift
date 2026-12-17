import Foundation
import Testing
@testable import Rhythm

@MainActor struct ItemSyncTests {
    @Test func legacySchemaNeverReceivesAnEventAsATask() throws {
        let event = RhythmTask(title: "面试", itemType: .event, movePolicy: .fixed)
        #expect(SyncService.ItemMetadata(event, supported: false) == nil)
        let task = RhythmTask(title: "准备", itemType: .task, movePolicy: .automatic)
        let legacy = try #require(SyncService.ItemMetadata(task, supported: false))
        #expect(String(decoding: try JSONEncoder().encode(legacy), as: UTF8.self) == "{}")
        #expect(SyncService.ItemMetadata(task, supported: true)?.move_policy == .automatic)
        #expect(SyncService.missingItemColumns(code: "42703", message: "column tasks.item_type does not exist"))
        #expect(!SyncService.missingItemColumns(code: "42501", message: "permission denied for item_type"))
    }

    @Test func cloudMetadataDoesNotContainParticipationOrLocalMemory() throws {
        let item = RhythmTask(title: "面试", itemType: .event, movePolicy: .proposeOnly)
        item.isInterview = true
        item.eventOutcome = .attended
        item.eventOutcomeAt = Date()
        let fields = try #require(SyncService.ItemMetadata(item, supported: true))
        let json = try JSONEncoder().encode(fields)
        let body = try JSONDecoder().decode([String: String].self, from: json)
        #expect(body == ["item_type": "event", "move_policy": "proposeOnly"])
    }
}
