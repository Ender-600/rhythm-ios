import Foundation
import Testing
@testable import Rhythm

@MainActor
struct TimeIntentTests {
    @Test func serverWindowIsNotADuration() throws {
        let raw = """
        {"confidence":0.9,"create_tasks":[{"title":"看书","time_kind":"window",
        "allowed_windows":[{"start":"2026-12-17T19:00:00+08:00","end":"2026-12-17T22:00:00+08:00"}],
        "duration_minutes":30,"deadline":"2026-12-17T21:00:00+08:00","deadline_is_hard":true}],
        "update_tasks":[{"action":"task_rescheduled","target_description":"跑步","time_kind":"window",
        "allowed_windows":[{"start":"2026-12-18T09:00:00+08:00","end":"2026-12-18T12:00:00+08:00"}]}]}
        """
        let response = try JSONDecoder().decode(LLMIntentResponse.self, from: Data(raw.utf8))
        let run = RhythmTask(title: "跑步")
        run.estimatedMinutes = 42
        let rows = BuddyCaptureDraft.prepare(response.toVoiceIntentResult(rawUtterance: ""), tasks: [run])
        try #require(rows.count == 2)
        let book = rows[0].makeTask(transcript: "", seconds: nil)
        #expect(book.allowedWindows.first?.duration == 10800)
        #expect(book.windowDuration == 1800)
        #expect(book.durationIsExplicit && book.deadlineIsHard && book.buddyConfirmed)
        #expect(rows[1].minutes == 42)
        #expect(rows[1].allowedWindows.first?.duration == 10800)
        #expect(run.windowStart == nil)
    }

    @Test func offlineWindowAndExplicitTime() throws {
        let result = try #require(BuddyLocalParser.parse("今晚看书半小时，明早九点开会"))
        let drafts = BuddyCaptureDraft.prepare(result, tasks: [])
        try #require(drafts.count == 2)
        #expect(drafts[0].allowedWindows.first?.duration == 10800)
        #expect(drafts[0].minutes == 30 && drafts[0].durationIsExplicit)
        #expect(drafts[1].allowedWindows.isEmpty && !drafts[1].flexible)
        #expect(!drafts[1].durationIsExplicit)
        let moved = try #require(BuddyLocalParser.parse("把跑步改到明天上午"))
        let task = RhythmTask(title: "跑步")
        task.estimatedMinutes = 50
        let row = try #require(BuddyCaptureDraft.prepare(moved, tasks: [task]).first)
        #expect(row.targetID == task.id && row.minutes == 50)
        #expect(row.allowedWindows.first?.duration == 10800)
    }

    @Test func offlineDeadlineIsNotAnAppointmentOrACompletion() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3600))
        let now = try #require(cal.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 9)))
        let intents = try #require(BuddyLocalParser.parse("必须在明天下午五点前完成周报半小时", now: now, calendar: cal))
        let due = try #require(cal.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 17)))
        let draft = try #require(BuddyCaptureDraft.prepare(intents, tasks: []).first)
        #expect(intents.updateIntents.isEmpty && draft.start == nil && draft.title == "周报")
        #expect(draft.minutes == 30 && draft.deadline == due && draft.deadlineIsHard)
        let soft = try #require(BuddyLocalParser.parse("明天上午写报告尽量在明天17:00前", now: now, calendar: cal))
        let second = try #require(BuddyCaptureDraft.prepare(soft, tasks: []).first)
        #expect(second.deadline == due && !second.deadlineIsHard)
        #expect(second.title == "写报告" && second.allowedWindows.first?.duration == 10800)
    }

    @Test func legacyWindowsAndUndo() throws {
        let raw = """
        {"confidence":0.9,"create_tasks":[{"title":"看书","is_flexible":true,
        "schedule_start":"2026-12-17T19:00:00+08:00","schedule_end":"2026-12-17T22:00:00+08:00"}]}
        """
        let response = try JSONDecoder().decode(LLMIntentResponse.self, from: Data(raw.utf8))
        let row = try #require(BuddyCaptureDraft.prepare(response.toVoiceIntentResult(rawUtterance: ""), tasks: []).first)
        let task = row.makeTask(transcript: "", seconds: nil)
        #expect(task.windowDuration == 1800 && task.buddyConfirmed)
        #expect(task.allowedWindows.first?.duration == 10800)
        #expect(!task.durationIsExplicit)
    }
}
