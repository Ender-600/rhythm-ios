import Foundation
import SwiftData
import Testing
@testable import Rhythm

@MainActor struct ItemDomainTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func legacyRowsDoNotGuessFromATitleOrGrantNewPermissions() {
        let task = RhythmTask(title: "面试", windowStart: start)
        #expect(task.itemType == .task && task.movePolicy == .fixed)
        task.scheduleSource = .auto
        task.buddyConfirmed = true
        #expect(task.movePolicy == .proposeOnly)
        task.buddyConfirmed = false
        #expect(task.canAutoPlan)
        task.buddyCalendarEntry = true
        #expect(task.itemType == .event && task.movePolicy == .fixed && !task.canAutoPlan)
        let inbox = RhythmTask(title: "会议")
        inbox.buddyInbox = true
        #expect(inbox.itemType == .task && inbox.movePolicy == .proposeOnly && !inbox.canAutoPlan)
    }

    @Test func policyIsIndependentOfTimingAndScheduleSource() {
        let item = RhythmTask(title: "写周报", windowStart: start, itemType: .task, movePolicy: .fixed)
        item.scheduleSource = .auto
        #expect(item.movePolicy == .fixed && !item.canAutoPlan)
        item.movePolicy = .proposeOnly
        #expect(!item.canAutoPlan && item.itemType == .task)
        item.movePolicy = .automatic
        #expect(item.canAutoPlan)
        item.itemType = .event
        #expect(item.movePolicy == .fixed && !item.canAutoPlan)
        item.movePolicy = .proposeOnly
        #expect(item.movePolicy == .proposeOnly && !item.canAutoPlan)
        item.movePolicy = .automatic
        #expect(item.movePolicy == .fixed && !item.canAutoPlan)
        item.movePolicyRaw = "unknown"
        #expect(item.movePolicy == .fixed)
    }

    @Test func eventHasItsOwnLifecycle() {
        let event = RhythmTask(title: "面试", windowStart: start, itemType: .event)
        let end = start.addingTimeInterval(1800)
        #expect(!event.recordEventOutcome(.attended, now: end))
        event.windowEnd = end
        event.start()
        event.complete(actualMinutes: 30)
        event.skip()
        event.snoozeUntil(end)
        #expect(event.status == .notStarted && event.actualMinutes == nil && event.snoozeCount == 0)
        #expect(event.windowStart == start && event.confirmedActivityEnd == nil)
        #expect(!event.recordEventOutcome(.attended, now: start.addingTimeInterval(-1)))
        #expect(event.recordEventOutcome(.attended, now: end))
        #expect(!event.isActiveItem && event.confirmedActivityEnd == end && event.completedAt == nil)
        #expect(!event.recordEventOutcome(.cancelled, now: end))
        #expect(event.recordEventOutcome(.scheduled, now: end))
        #expect(event.isActiveItem && event.confirmedActivityEnd == nil)
        #expect(event.recordEventOutcome(.cancelled, now: end))
        #expect(!event.isActiveItem && event.confirmedActivityEnd == nil)
    }

    @Test func eventSurvivesDeleteUndoAndRefetch() throws {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self])
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
        let context = container.mainContext
        let event = RhythmTask(title: "面试", windowStart: start, windowEnd: start.addingTimeInterval(1800),
                               itemType: .event, movePolicy: .proposeOnly)
        event.isInterview = true
        event.recordEventOutcome(.attended, now: start.addingTimeInterval(2000))
        context.insert(event)
        try context.save()
        let snapshot = BuddyTaskSnapshot(event)
        context.delete(event)
        try context.save()
        _ = snapshot.restore(in: context)
        try context.save()
        let reader = ModelContext(container)
        let copy = try #require(reader.fetch(FetchDescriptor<RhythmTask>()).first)
        #expect(copy.itemType == .event && copy.movePolicy == .proposeOnly)
        #expect(copy.eventOutcome == .attended && copy.confirmedActivityEnd == start.addingTimeInterval(2000))
        #expect(copy.isInterview && copy.status == .notStarted)
    }
}
