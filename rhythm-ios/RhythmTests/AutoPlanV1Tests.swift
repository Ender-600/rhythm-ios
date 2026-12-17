import Foundation
import SwiftData
import Testing
@testable import Rhythm

@Suite("AutoPlan constraints, preferences and commit safety")
@MainActor
struct AutoPlanV1Tests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: hour, minute: minute))!
    }

    private var config: AutoPlanConfig {
        AutoPlanConfig(dayStartHour: 9, dayEndHour: 21, calendar: calendar, protectLunch: true, transitionMinutes: 5)
    }

    private func task(id: UUID = UUID(), minutes: Int = 30, windows: [DateInterval] = []) -> AutoPlanCandidate {
        AutoPlanCandidate(id: id, rank: nil, prioritySortOrder: 1, createdAt: at(7), estimatedMinutes: minutes,
                          bufferMinutes: 0, deadline: nil, allowedWindows: windows)
    }

    @Test func eveningWindowMatchesSingleAndBatchPlanning() throws {
        let allowed = [DateInterval(start: at(19), end: at(22))]
        let meeting = BuddyBusyTime(title: "会议", start: at(19), end: at(20))
        let single = BuddyAvailability(busy: [meeting], calendar: calendar, openMinute: 540,
                                       closeMinute: 1260, protectLunch: true)
        let result = single.proposal(from: at(9, 10), minutes: 30, allowedWindows: allowed)
        #expect(result.windowStart == at(20, 5))
        #expect(result.windowEnd == at(20, 35))
        let batch = AutoPlanEngine.plan(
            candidates: [task(windows: allowed)],
            obstacles: [AutoPlanObstacle(start: meeting.start, end: meeting.end)], now: at(9, 10), config: config
        )
        #expect(batch.first?.windowStart == result.windowStart)
        #expect(batch.first?.windowEnd == result.windowEnd)
        let none = single.proposal(from: at(9, 10), minutes: 60, allowedWindows: allowed)
        #expect(none.windowStart == nil && none.issue == .noSlotInWindow)
    }

    @Test func separateWindowsNeverBridgeLunchOrOtherGaps() {
        let windows = [
            DateInterval(start: at(14), end: at(14, 15)),
            DateInterval(start: at(11, 40), end: at(13, 15))
        ]
        let schedule = BuddyAvailability(busy: [], calendar: calendar, openMinute: 540,
                                         closeMinute: 1260, protectLunch: true)
        #expect(schedule.available(from: at(9), minutes: 30, allowedWindows: windows) == nil)
        #expect(schedule.available(from: at(9), minutes: 20, allowedWindows: windows) == at(11, 40))
        #expect(schedule.available(from: at(12), minutes: 15, allowedWindows: windows) == at(13))
        #expect(schedule.available(from: at(9), minutes: 1, allowedWindows: [DateInterval(start: at(10), duration: 0)]) == nil)
    }

    @Test func deadlinesAndRecoveryCannotDisplaceHardConstraints() {
        let gap = AutoPlanGap(preferenceID: UUID(), start: at(15, 40), minutes: 30)
        let schedule = BuddyAvailability(busy: [], calendar: calendar, openMinute: 540, closeMinute: 1260,
                                         protectLunch: true, preferredGaps: [gap])
        let insufficient = schedule.proposal(from: at(15, 40), minutes: 30, deadline: at(16), deadlineIsHard: true)
        #expect(insufficient.windowStart == nil && insufficient.issue == .deadlineConflict)
        let late = schedule.proposal(from: at(15, 40), minutes: 30, deadline: at(16))
        #expect(late.windowStart == at(15, 40) && late.issue == .late)
        let exact = schedule.proposal(from: at(15, 40), minutes: 30, deadline: at(16, 10), deadlineIsHard: true)
        #expect(exact.windowStart == at(15, 40) && exact.preferenceIDs.isEmpty)
        let priorGap = schedule.proposal(from: at(15, 55), minutes: 30)
        #expect(priorGap.windowStart == at(16, 10))
        #expect(priorGap.preferenceIDs == [gap.preferenceID])
        #expect(schedule.proposal(from: at(16, 10), minutes: 30).preferenceIDs.isEmpty)
    }

    @Test func schedulingTieBreaksAreStableAndValidOriginalSlotsAreKept() {
        let early = task(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!)
        let late = task(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!)
        var unchanged = task()
        unchanged.previousStart = at(14, 15)
        unchanged.previousEnd = at(14, 45)
        let assignments = AutoPlanEngine.plan(candidates: [late, unchanged, early], obstacles: [], now: at(8), config: config)
        #expect(assignments.first?.taskId == early.id)
        #expect(assignments.first(where: { $0.taskId == unchanged.id })?.windowStart == at(14, 15))
        #expect(assignments == AutoPlanEngine.plan(candidates: [early, late, unchanged], obstacles: [], now: at(8), config: config))
    }

    private func planner() throws -> (ModelContainer, AutoPlanService) {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self, EventLog.self])
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
        let scheduler = NotificationScheduler()
        scheduler.isolated = true
        let log = EventLogService()
        log.configure(with: container.mainContext)
        let service = AutoPlanService(notificationScheduler: scheduler, eventLogService: log)
        service.config = config
        service.configure(with: container.mainContext, replanOnStartup: false)
        return (container, service)
    }

    @Test func previewIsReadOnlyAndRejectsChangedOccupancyAndPreferences() async throws {
        let (container, service) = try planner()
        let context = container.mainContext
        let notes = RhythmTask(title: "笔记")
        let interview = RhythmTask(title: "面试")
        interview.status = .done
        interview.completedAt = at(15, 40)
        context.insert(interview)
        context.insert(notes)
        try context.save()
        let rule = AutoPlanGap(preferenceID: UUID(), start: at(15, 40), minutes: 30)
        service.preferredGaps = { tasks, _ in tasks.contains(where: { $0.completedAt != nil }) ? [rule] : [] }
        let proposal = try #require(service.preview(now: at(15, 40)))
        #expect(notes.windowStart == nil)
        #expect(proposal.assignments.count == 1)
        #expect(proposal.assignments.first?.windowStart == at(16, 10))
        #expect(try context.fetchCount(FetchDescriptor<TaskScheduleChange>()) == 0)
        service.preferredGaps = { _, _ in [] }
        let appliedOld = await service.apply(proposal, now: at(15, 40))
        #expect(!appliedOld && notes.windowStart == nil)
        let updated = try #require(service.preview(now: at(15, 40)))
        #expect(updated.assignments.first?.windowStart == at(15, 40))
        let meeting = RhythmTask(title: "临时会议", windowStart: at(15, 40), windowEnd: at(16))
        context.insert(meeting)
        try context.save()
        let appliedConflict = await service.apply(updated, now: at(15, 40))
        #expect(!appliedConflict && notes.windowStart == nil)
    }

    @Test func historyAppliesOnlyToUnspecifiedDurationsAndUndoNeverOverwritesANewEdit() async throws {
        let (container, service) = try planner()
        let context = container.mainContext
        let weekly = RhythmTask(title: "周报")
        weekly.durationIsExplicit = false
        let reading = RhythmTask(title: "阅读")
        reading.durationIsExplicit = true
        reading.estimatedMinutes = 20
        context.insert(weekly)
        context.insert(reading)
        try context.save()
        service.historyEstimate = { _ in 55 }
        var actions: [Bool] = []
        service.didApply = { _, _, _, _, undo in actions.append(undo) }
        let proposal = try #require(service.preview(now: at(9)))
        let applied = await service.apply(proposal, now: at(9))
        #expect(applied)
        #expect(weekly.windowDuration == TimeInterval(55 * 60))
        #expect(reading.windowDuration == TimeInterval(20 * 60))
        let restored = await service.undo(proposal, now: at(9))
        #expect(restored && weekly.windowStart == nil && reading.windowStart == nil)
        #expect(actions == [false, false, true, true])
        let fresh = try #require(service.preview(now: at(9)))
        let reapplied = await service.apply(fresh, now: at(9))
        #expect(reapplied)
        weekly.buddyConfirmed = true
        try context.save()
        let staleUndo = await service.undo(fresh, now: at(9))
        #expect(!staleUndo && weekly.windowStart != nil && reading.windowStart != nil)
    }
}
