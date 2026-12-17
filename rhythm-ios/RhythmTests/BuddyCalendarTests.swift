import Foundation
import Testing
@testable import Rhythm

@MainActor
@Suite("搭子日历")
struct BuddyCalendarTests {
    private func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) throws -> Date {
        try #require(BuddyDates.calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)))
    }

    private func item(_ id: String, _ start: Date, _ end: Date, allDay: Bool = false) -> BuddyCalendarItem {
        BuddyCalendarItem(id: id, taskID: nil, title: id, start: start, end: end, category: .work, allDay: allDay)
    }

    @Test func weekdayStripAndMonthBounds() throws {
        let thursday = try date(17, 19)
        let monday = try date(14)
        #expect(BuddyDates.monday(thursday) == monday)
        #expect(BuddyDates.weekday(thursday) == 3)
        let february = BuddyDates.adding(.month, 2, to: BuddyDates.month(thursday))
        #expect(BuddyDates.number(.year, february) == 2027)
        #expect(BuddyDates.number(.day, BuddyDates.select(31, in: february)) == 28)
        let leap = BuddyDates.adding(.year, 1, to: february)
        #expect(BuddyDates.number(.day, BuddyDates.select(31, in: leap)) == 29)
    }

    @Test func crossingMidnightAndAllDayEnds() throws {
        let yesterday = try date(16)
        let today = try date(17)
        let tomorrow = try date(18)
        let items = try [
            item("跨天", date(16, 23, 30), date(17, 1)),
            item("全天", today, tomorrow, allDay: true),
            item("午夜结束", date(17, 21), tomorrow)
        ]
        let index = BuddyCalendarIndex(items)
        #expect(index[yesterday].map(\.id) == ["跨天"])
        #expect(index[today].map(\.id) == ["跨天", "全天", "午夜结束"])
        #expect(index[tomorrow].isEmpty)
        let span = item("全天活动", yesterday, tomorrow, allDay: true)
        #expect(span.dateLabel.hasSuffix("12 月 17 日"))
        let day = BuddyCalendarSlot.layout(index[today], on: today, hourHeight: 60, compact: false)
        #expect(day.map(\.id) == ["跨天", "午夜结束"])
        #expect(day.first?.top == 0)
        #expect(day.first?.bottom == 60)
        #expect(day.last?.bottom == 1440)
    }

    @Test func collisionsReuseLanesAndReleaseFullWidth() throws {
        let items = try [
            item("短会", date(17, 10, 15), date(17, 10, 45)),
            item("会后", date(17, 10, 45), date(17, 11, 15)),
            item("上午", date(17, 10), date(17, 12)),
            item("中午", date(17, 12), date(17, 13))
        ]
        let slots = BuddyCalendarSlot.layout(items, on: try date(17), hourHeight: 60, compact: true)
        #expect(slots.map(\.lane) == [0, 1, 1, 0])
        #expect(slots.map(\.lanes) == [2, 2, 2, 1])
    }

    @Test func recurringAppleEventsAndTaskCategories() throws {
        let first = try AppleCalendarEvent(id: "repeated", title: "周会", startDate: date(17, 17), endDate: date(17, 18), calendarTitle: "公司")
        let second = try AppleCalendarEvent(id: "repeated", title: "周会", startDate: date(24, 17), endDate: date(24, 18), calendarTitle: "公司")
        #expect(BuddyCalendarItem.system(first).id != BuddyCalendarItem.system(second).id)
        let task = try RhythmTask(title: "跑步", windowStart: date(17, 18))
        task.buddyCategory = "运动"
        task.estimatedMinutes = 40
        let event = try #require(BuddyCalendarItem.local(task))
        #expect(event.end.timeIntervalSince(event.start) == 2400)
        #expect(event.category == .exercise)
        #expect(!event.isEntry)
        task.buddyInbox = true
        #expect(BuddyCalendarItem.local(task) == nil)
    }

    @Test func exportedEventsFollowTheOriginalCategoryFilter() throws {
        let start = try date(17, 15)
        let end = try date(17, 16)
        let task = RhythmTask(title: "项目会", windowStart: start, windowEnd: end)
        task.appleCalendarEventIdentifier = "export"
        let calendar = [
            AppleCalendarEvent(id: "export", title: task.title, startDate: start, endDate: end, calendarTitle: "公司"),
            AppleCalendarEvent(id: "other", title: "订阅活动", startDate: start, endDate: end, calendarTitle: "订阅")
        ]
        let system = BuddyCalendarCategory.system.bit
        let work = BuddyCalendarCategory.work.bit
        let both = BuddyCalendarIndex(tasks: [task], systemEvents: calendar, filter: work | system)
        #expect(both[start].count == 2)
        #expect(both[start].contains { $0.taskID == task.id })
        let filtered = BuddyCalendarIndex(tasks: [task], systemEvents: calendar, filter: system)
        #expect(filtered[start].map(\.title) == ["订阅活动"])
        let empty = BuddyCalendarIndex(tasks: [task], systemEvents: calendar, filter: 0)
        #expect(empty.events.isEmpty)
    }

    @Test func scopeFiltersBothSearchAndDaysWhilePreservingCategoryAndExportRules() throws {
        let start = try date(17, 23), finish = try date(18, 1)
        let task = RhythmTask(title: "准备面试", windowStart: start, windowEnd: finish, itemType: .task, movePolicy: .fixed)
        task.appleCalendarEventIdentifier = "exported-task"
        let interview = RhythmTask(title: "面试", windowStart: start, windowEnd: finish, itemType: .event)
        let inbox = RhythmTask(title: "写周报", windowStart: start, windowEnd: finish, itemType: .task)
        inbox.buddyInbox = true
        let external = [
            AppleCalendarEvent(id: "exported-task", title: task.title, startDate: start, endDate: finish, calendarTitle: "本机"),
            AppleCalendarEvent(id: "other", title: "晚会", startDate: start, endDate: finish, calendarTitle: "订阅")
        ]
        let enabled = BuddyCalendarCategory.work.bit | BuddyCalendarCategory.system.bit
        func filtered(_ scope: ItemType?, _ categories: Int) -> BuddyCalendarIndex {
            BuddyCalendarIndex(tasks: [task, interview, inbox], systemEvents: external, filter: categories, scope: scope)
        }
        let all = filtered(nil, enabled)
        let events = filtered(.event, enabled)
        let tasks = filtered(.task, enabled)
        #expect(all.events.count == 3)
        #expect(Set(events.events.map(\.title)) == ["面试", "晚会"])
        #expect(tasks.events.map(\.taskID) == [task.id])
        for day in [start, finish] {
            #expect(events[day] == events.events)
            #expect(tasks[day] == tasks.events)
        }
        #expect(filtered(.event, BuddyCalendarCategory.work.bit).events.map(\.taskID) == [interview.id])
        #expect(filtered(.event, BuddyCalendarCategory.system.bit).events.map(\.title) == ["晚会"])
        #expect(filtered(.task, BuddyCalendarCategory.system.bit).events.isEmpty)
    }

    @Test func fixedTasksLocalEventsAndAppleEventsKeepDistinctActions() throws {
        let start = try date(17, 13), end = try date(17, 14)
        let task = RhythmTask(title: "准备面试", windowStart: start, windowEnd: end, itemType: .task, movePolicy: .fixed)
        let taskRow = try #require(BuddyCalendarItem.local(task))
        #expect(!taskRow.isEntry && !taskRow.canEditEvent && !taskRow.canConfirmAttendance(at: end))
        let apple = AppleCalendarEvent(id: "apple", title: "面试", startDate: start, endDate: end, calendarTitle: "工作")
        let readOnly = BuddyCalendarItem.system(apple)
        #expect(readOnly.isEntry && !readOnly.isLocalEvent && !readOnly.canConfirmAttendance(at: end))
        let meeting = RhythmTask(title: "面试", windowStart: start, windowEnd: end, itemType: .event, movePolicy: .proposeOnly)
        meeting.isInterview = true
        meeting.priority = .urgent
        meeting.allowedWindows = [DateInterval(start: start, end: end)]
        let event = try #require(BuddyCalendarItem.local(meeting))
        #expect(event.canEditEvent && event.movePolicy == .proposeOnly && event.isInterview && event.priority == .urgent)
        #expect(!event.replacesWindows(with: DateInterval(start: start, end: end)))
        #expect(event.replacesWindows(with: DateInterval(start: end, duration: 60)))
        #expect(!event.canConfirmAttendance(at: start.addingTimeInterval(-60)))
        #expect(event.canConfirmAttendance(at: start) && event.canConfirmAttendance(at: end))
        #expect(event.eventOutcome == .scheduled && event.statusLabel == nil)
        meeting.recordEventOutcome(.attended, now: end)
        let attended = try #require(BuddyCalendarItem.local(meeting))
        #expect(attended != event && !attended.canEditEvent && !attended.canConfirmAttendance(at: end))
        #expect(!attended.done && attended.statusLabel == "已参加")
    }

    @Test func cancelledEventsCanBeRestoredWithoutBlockingCalendarLanes() throws {
        let start = try date(17, 14), end = try date(17, 15)
        let meeting = RhythmTask(title: "聚餐", windowStart: start, windowEnd: end, itemType: .event)
        meeting.recordEventOutcome(.cancelled, now: start)
        let task = RhythmTask(title: "写作", windowStart: start, windowEnd: end, itemType: .task)
        let index = BuddyCalendarIndex(tasks: [meeting, task], systemEvents: [], filter: BuddyCalendarCategory.work.bit)
        let cancelled = try #require(index[start].first { $0.taskID == meeting.id })
        #expect(cancelled.inHeader && cancelled.cancelled && !cancelled.canEditEvent)
        let slots = BuddyCalendarSlot.layout(index[start], on: start, hourHeight: 60, compact: false)
        #expect(slots.count == 1 && slots.first?.item.taskID == task.id && slots.first?.lanes == 1)
        meeting.recordEventOutcome(.scheduled, now: start)
        let restored = try #require(BuddyCalendarItem.local(meeting))
        #expect(!restored.inHeader && restored.canEditEvent)
        meeting.windowEnd = nil
        let invalid = try #require(BuddyCalendarItem.local(meeting))
        #expect(!invalid.canConfirmAttendance(at: end))
    }
}
