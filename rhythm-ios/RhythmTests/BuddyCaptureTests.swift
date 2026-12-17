import Foundation
import Testing
@testable import Rhythm

@Suite("搭子快速添加")
@MainActor
struct BuddyCaptureTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        return calendar
    }()

    private func date(_ hour: Int, _ minute: Int = 0, tomorrow: Bool = false) -> Date {
        let components = DateComponents(year: tomorrow ? 2027 : 2026, month: tomorrow ? 1 : 12,
                                        day: tomorrow ? 1 : 31, hour: hour, minute: minute)
        return calendar.date(from: components)!
    }

    private func parsed(_ utterance: String) throws -> VoiceIntentResult {
        try #require(BuddyLocalParser.parse(utterance, now: date(15), calendar: calendar))
    }

    @Test("一句话里的两个时段跨年，保留原话和提醒对象")
    func twoItems() throws {
        let text = "今晚八点读书半小时，明早提醒我回邮件。"
        let result = try parsed(text)
        let drafts = BuddyCaptureDraft.prepare(result, tasks: [])
        try #require(drafts.count == 2)
        #expect(drafts.map(\.title) == ["读书", "回邮件"])
        #expect(drafts[0].start == date(20))
        #expect(drafts[0].end == date(20, 30))
        #expect(drafts[1].start == date(9, tomorrow: true))
        #expect(drafts[1].end == date(9, 15, tomorrow: true))
        let first = drafts[0].makeTask(transcript: text, seconds: 7)
        let second = drafts[1].makeTask(transcript: text, seconds: 7)
        #expect(first.scheduleSource == .manual)
        #expect(second.scheduleSource == .auto)
        #expect(second.buddyConfirmed)
        #expect(first.utterance?.id != second.utterance?.id)
        #expect(first.utterance?.rawText == text)
        #expect(second.utterance?.durationSeconds == 7)
    }

    @Test("明确的时刻与没有日期的时长分别保留")
    func specificTimeAndUnscheduled() throws {
        let result = try parsed("明天下午三点半开会一个半小时，然后做饭45分钟")
        let drafts = BuddyCaptureDraft.prepare(result, tasks: [])
        try #require(drafts.count == 2)
        #expect(drafts[0].start == date(15, 30, tomorrow: true))
        #expect(drafts[0].end == date(17, tomorrow: true))
        let pending = drafts[1].makeTask(transcript: result.rawUtterance, seconds: nil)
        #expect(pending.buddyInbox)
        #expect(pending.windowStart == nil)
        #expect(pending.title == "做饭")
        #expect(pending.estimatedMinutes == 45)
    }

    @Test("同一句话里的时刻共享日期，相对提醒从现在计算")
    func carryDateAndRelativeReminder() throws {
        let schedule = try parsed("1月1日下午三点开会，五点跑步")
        let drafts = BuddyCaptureDraft.prepare(schedule, tasks: [])
        #expect(drafts.map(\.title) == ["开会", "跑步"])
        #expect(drafts.compactMap(\.start) == [date(15, tomorrow: true), date(17, tomorrow: true)])
        let reminder = try parsed("半小时后提醒我喝水")
        #expect(reminder.createIntents.first?.title == "喝水")
        #expect(reminder.createIntents.first?.scheduleWindow?.start == date(15, 30))
    }

    @Test("指代不明时只展示可移动的任务，选中后不立即修改")
    func chooseTarget() throws {
        let fixed = RhythmTask(title: "周会", windowStart: date(17))
        let movable = RhythmTask(title: "跑步", windowStart: date(18, 17), windowEnd: date(18, 57))
        movable.scheduleSource = .auto
        let finished = RhythmTask(title: "买水")
        finished.complete()
        let calendarEntry = RhythmTask(title: "会议")
        calendarEntry.buddyCalendarEntry = true
        let tasks = [fixed, movable, finished, calendarEntry]
        let result = try parsed("帮我往后推半小时")
        var draft = try #require(BuddyCaptureDraft.prepare(result, tasks: tasks).first)
        #expect(draft.targetID == nil)
        #expect(draft.candidates(in: tasks).map(\.id) == [movable.id])
        draft.target(movable, now: date(16))
        #expect(draft.start == date(18, 47))
        #expect(draft.end == date(19, 27))
        #expect(movable.windowStart == date(18, 17))
        #expect(movable.snoozeCount == 0)
        #expect(draft.stillTargets(movable))
        movable.windowEnd = date(19)
        #expect(!draft.stillTargets(movable))
    }

    @Test("重名不猜测对象，完成操作到确认时才写入")
    func duplicateTargets() throws {
        let a = RhythmTask(title: "跑步", windowStart: date(7))
        let b = RhythmTask(title: "跑步", windowStart: date(19))
        let result = try parsed("完成跑步")
        var draft = try #require(BuddyCaptureDraft.prepare(result, tasks: [a, b]).first)
        #expect(draft.targetID == nil)
        draft.target(a)
        #expect(a.status == .notStarted)
        draft.apply(to: a)
        #expect(a.status == .done)
        #expect(b.status == .notStarted)
    }

    @Test("后端省略时间描述时仍识别 ISO 时间")
    func backendWithoutLabels() throws {
        let input = """
        {
          "confidence": 0.9,
          "create_tasks": [{"title":"读书","schedule_start":"2026-12-31T20:00:00+08:00","schedule_end":"2026-12-31T20:45:00+08:00"}],
          "update_tasks": [{"action":"task_rescheduled","target_description":"跑步","new_schedule_start":"2027-01-01T10:30:00.000+08:00"}]
        }
        """
        let response = try JSONDecoder().decode(LLMIntentResponse.self, from: Data(input.utf8))
        let result = response.toVoiceIntentResult(rawUtterance: "读书，跑步改到明天")
        #expect(result.createIntents.first?.scheduleWindow?.start == date(20))
        #expect(result.createIntents.first?.scheduleWindow?.end == date(20, 45))
        #expect(result.updateIntents.first?.parameters?.newSchedule?.start == date(10, 30, tomorrow: true))
    }
}
