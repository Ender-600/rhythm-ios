import Foundation
import Testing
@testable import Rhythm

@MainActor
struct BuddyTaskListTests {
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func taskTypeWinsOverCalendarTimeTitleAndMovePolicy() {
        let work = RhythmTask(title: "面试", windowStart: date, itemType: .task, movePolicy: .fixed)
        let event = RhythmTask(title: "面试", windowStart: date, itemType: .event, movePolicy: .proposeOnly)
        let legacyEvent = RhythmTask(title: "会议")
        legacyEvent.buddyCalendarEntry = true
        let legacyTask = RhythmTask(title: "会议笔记")
        let list = BuddyTaskListData([work, event, legacyTask, legacyEvent])

        #expect(list.sections(matching: nil) == [.scheduled, .inbox])
        #expect(list[.scheduled].map(\.id) == [work.id])
        #expect(list[.inbox].map(\.id) == [legacyTask.id])
    }

    @Test func statusChangesMoveTasksBetweenDistinctSections() {
        let task = RhythmTask(title: "写周报", windowStart: date)
        let deferred = RhythmTask(title: "买牛奶")
        deferred.buddyInbox = true
        let tasks = [task, deferred]
        task.start()
        #expect(BuddyTaskListData(tasks)[.scheduled].first?.id == task.id)
        task.pause()
        #expect(BuddyTaskListData(tasks)[.scheduled].first?.id == task.id)
        task.complete()
        deferred.skip()

        let list = BuddyTaskListData(tasks)
        #expect(list.sections(matching: nil) == [.completed, .skipped])
        #expect(list.sections(matching: .inbox).isEmpty)
        #expect(list.sections(matching: .completed) == [.completed])
        #expect(list[.completed].map(\.id) == [task.id])
        #expect(list[.skipped].map(\.id) == [deferred.id])
    }

    @Test func searchFiltersTaskTitlesAcrossStatuses() {
        let pending = RhythmTask(title: "整理 iOS 笔记")
        let finished = RhythmTask(title: "读 iOS 文档")
        finished.complete()
        let event = RhythmTask(title: "iOS 面试", windowStart: date, itemType: .event)
        let unrelated = RhythmTask(title: "跑步")
        unrelated.notes = "iOS"
        let items = [pending, finished, event, unrelated]

        let list = BuddyTaskListData(items, query: "  ios\n")
        #expect(list.sections(matching: nil) == [.inbox, .completed])
        #expect(list[.inbox].map(\.id) == [pending.id])
        #expect(list[.completed].map(\.id) == [finished.id])
        #expect(BuddyTaskListData(items, query: "  ")[.inbox].count == 2)
        #expect(BuddyTaskListData(items, query: "不存在").sections(matching: nil).isEmpty)
    }

    @Test func focusPrecedesScheduledTimeAndManualRankPrecedesPriority() {
        let first = RhythmTask(title: "一", windowStart: date)
        let second = RhythmTask(title: "二", windowStart: date.addingTimeInterval(60))
        let current = RhythmTask(title: "三", windowStart: date.addingTimeInterval(120))
        current.start()
        let ranked = RhythmTask(title: "手动置顶", priority: .low)
        ranked.prioritizationRank = 1
        let urgent = RhythmTask(title: "重要", priority: .urgent)
        let ordinary = RhythmTask(title: "一般")
        let list = BuddyTaskListData([ordinary, second, first, urgent, current, ranked])

        #expect(list[.scheduled].map(\.id) == [current.id, first.id, second.id])
        #expect(list[.inbox].map(\.id) == [ranked.id, urgent.id, ordinary.id])
    }
}
