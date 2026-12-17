import Foundation
import Testing
@testable import Rhythm

@MainActor
struct BuddyConversationTests {
    @Test func localRepliesRequireAnEntireQuestionOrGreeting() {
        #expect(BuddyTurn.local(" Hello! ", tasks: []) != nil)
        #expect(BuddyTurn.local("今天有什么安排？", tasks: []) != nil)
        #expect(BuddyTurn.local("你好，明天上午十点面试", tasks: []) == nil)
        #expect(BuddyTurn.local("明晚12点到凌晨1点有一场面试", tasks: []) == nil)
        #expect(BuddyTurn.local("看看任务，然后把周报延后半小时", tasks: []) == nil)
    }

    @Test func taskSummaryMatchesTheOpenSectionsOfTheTaskList() throws {
        let scheduled = RhythmTask(title: "写周报", windowStart: .now, itemType: .task, movePolicy: .fixed)
        let inbox = RhythmTask(title: "看书")
        let event = RhythmTask(title: "面试", windowStart: .now, itemType: .event)
        let skipped = RhythmTask(title: "已跳过")
        skipped.skip()
        let done = RhythmTask(title: "已完成")
        done.complete()
        let items = [inbox, done, event, scheduled, skipped]
        let turn = try #require(BuddyTurn.local("看看任务", tasks: items))
        #expect(turn.reply.contains("2 项任务"))
        #expect(turn.reply.contains("1 项待安排"))
        guard case .tasks = turn.link else {
            Issue.record("The task summary should lead to the task list")
            return
        }
    }

    @Test func tomorrowReplyAndLinkShareTheSameLocalDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 23)))
        let midnight = now.addingTimeInterval(3600)
        let event = RhythmTask(title: "面试", windowStart: midnight, windowEnd: midnight.addingTimeInterval(3600),
                               itemType: .event)
        let task = RhythmTask(title: "整理笔记", windowStart: midnight.addingTimeInterval(7200))
        let canceled = RhythmTask(title: "取消的会议", windowStart: midnight, itemType: .event)
        canceled.eventOutcome = .cancelled
        let today = RhythmTask(title: "今天的任务", windowStart: now)
        let turn = try #require(BuddyTurn.local("明天有什么日程？", tasks: [task, canceled, today, event],
                                              now: now, calendar: calendar))
        #expect(turn.reply.contains("2 项安排"))
        #expect(turn.reply.contains("00:00  " + event.title))
        #expect(turn.reply.contains(task.title))
        #expect(!turn.reply.contains(today.title))
        #expect(!turn.reply.contains(canceled.title))
        guard case .calendar(let day) = turn.link else {
            Issue.record("The schedule summary should lead to the calendar")
            return
        }
        #expect(calendar.isDate(day, inSameDayAs: midnight))
    }
}
