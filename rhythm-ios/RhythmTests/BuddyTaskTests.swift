import Foundation
import SwiftData
import Testing
@testable import Rhythm

@Suite("Buddy task planning and focus")
@MainActor
struct BuddyTaskTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private func date(_ hour: Int, _ minute: Int = 0, day: Int = 14) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func slots(_ busy: [BuddyBusyTime] = [], lunch: Bool = true) -> BuddyAvailability {
        BuddyAvailability(busy: busy, calendar: calendar, openMinute: 555, closeMinute: 1_255, protectLunch: lunch)
    }

    @Test("Meeting boundaries are free, overlaps suggest a five-minute transition")
    func conflict() {
        let meeting = BuddyBusyTime(title: "产品周会", start: date(17), end: date(17, 45))
        let schedule = slots([meeting])
        #expect(schedule.conflict(start: date(16, 30), end: date(17)) == nil)
        #expect(schedule.conflict(start: date(17, 45), end: date(18)) == nil)
        #expect(schedule.conflict(start: date(16, 59), end: date(17, 1)) == meeting)
        #expect(schedule.available(from: date(17), minutes: 30) == date(17, 50))
    }

    @Test("Planning honors minute-level start and end boundaries and optional lunch")
    func workingTime() {
        let protected = slots()
        #expect(protected.available(from: date(7), minutes: 30) == date(9, 15))
        #expect(protected.available(from: date(20, 25), minutes: 30) == date(20, 25))
        #expect(protected.available(from: date(20, 26), minutes: 30) == date(9, 15, day: 15))
        #expect(protected.available(from: date(11, 30), minutes: 30) == date(11, 30))
        #expect(protected.available(from: date(11, 35), minutes: 30) == date(13))
        #expect(protected.available(from: date(10, 17), minutes: 15) == date(10, 20))
        #expect(protected.available(from: date(10, 17), minutes: 15, preserveStart: true) == date(10, 17))
        #expect(protected.available(from: date(11, 37), minutes: 30, preserveStart: true) == date(13))
        #expect(slots(lunch: false).available(from: date(11, 35), minutes: 30) == date(11, 35))
        #expect(protected.available(from: date(9), minutes: 0) == nil)
    }

    @Test("Overlapping meetings and full horizons don't create false gaps")
    func multipleObstacles() {
        let a = BuddyBusyTime(title: "A", start: date(9), end: date(10))
        let b = BuddyBusyTime(title: "B", start: date(9, 40), end: date(11, 2))
        #expect(slots([b, a]).available(from: date(9), minutes: 15) == date(11, 10))
        let leave = BuddyBusyTime(title: "连续休假", start: date(0), end: date(0, day: 21))
        #expect(slots([leave]).available(from: date(9), minutes: 15) == nil)
    }

    @Test("Pausing survives long interruptions and never double-counts a resume")
    func clockPause() {
        var clock = BuddyFocusClock(minutes: 25)
        clock.resume(at: date(10))
        #expect(clock.text(at: date(10, 6)) == "19:00")
        clock.pause(at: date(10, 6))
        #expect(clock.text(at: date(11)) == "19:00")
        clock.resume(at: date(12))
        clock.resume(at: date(12, 1))
        #expect(clock.text(at: date(12, 18)) == "01:00")
        #expect(clock.text(at: date(14)) == "00:00")
        #expect(clock.progress(at: date(14)) == 1)
    }

    @Test("Existing focus time uses the saved ledger and clamps negative remaining time")
    func persistedTimer() {
        var clock = BuddyFocusClock(minutes: 25, elapsed: 378)
        #expect(clock.text(at: date(8)) == "18:42")
        clock.resume(at: date(8))
        #expect(clock.text(at: date(8).addingTimeInterval(-10)) == "18:42")
        #expect(clock.text(at: date(8, 18).addingTimeInterval(41.5)) == "00:01")
        var finished = BuddyFocusClock(minutes: 5, elapsed: 360)
        finished.resume(at: date(9))
        #expect(finished.deadline == nil)
        #expect(finished.remaining == 0)
    }

    @Test("Undo preserves shared relationships and restores a single copy of the schedule history")
    func restoreRelationships() throws {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self])
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
        let context = ModelContext(container)
        let task = RhythmTask(title: "读书", windowStart: date(9), windowEnd: date(10))
        let speech = Utterance(rawText: "九点读书")
        let tag = Tag(name: "学习")
        let change = TaskScheduleChange(changeType: .snoozed, previousWindowStart: date(8),
                                        previousWindowEnd: date(9), newWindowStart: date(9),
                                        newWindowEnd: date(10), snoozeOption: .oneHour)
        let taskID = task.id, changeID = change.id
        context.insert(task)
        context.insert(speech)
        context.insert(tag)
        context.insert(change)
        task.utterance = speech
        task.tags = [tag]
        task.scheduleChanges = [change]
        task.totalActiveSeconds = 87
        task.appleCalendarEventIdentifier = "calendar-record"
        try context.save()

        let snapshot = BuddyTaskSnapshot(task)
        #expect(speech.task === task)
        context.delete(task)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<TaskScheduleChange>()) == 0)
        let copy = snapshot.restore(in: context)
        try context.save()
        #expect(copy.id == taskID)
        #expect(copy.totalActiveSeconds == 87)
        #expect(copy.appleCalendarEventIdentifier == "calendar-record")
        #expect(try context.fetchCount(FetchDescriptor<TaskScheduleChange>()) == 1)
        #expect(copy.scheduleChanges?.first?.id == changeID)
        #expect(copy.scheduleChanges?.first?.task?.id == taskID)
        #expect(speech.task?.id == taskID)
        #expect(tag.tasks?.first?.id == taskID)
    }
}
