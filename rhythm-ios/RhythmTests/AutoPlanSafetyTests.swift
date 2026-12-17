import Foundation
import SwiftData
import Testing
@testable import Rhythm

@Suite("AutoPlan protects existing commitments")
@MainActor
struct AutoPlanSafetyTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private func at(_ hour: Int, _ minute: Int = 0, day: Int = 17) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func planner(_ tasks: [RhythmTask]) throws -> (ModelContainer, AutoPlanService) {
        let schema = Schema([RhythmTask.self, Utterance.self, Tag.self, TaskScheduleChange.self, EventLog.self])
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
        for task in tasks { container.mainContext.insert(task) }
        try container.mainContext.save()
        let scheduler = NotificationScheduler()
        scheduler.isolated = true
        let log = EventLogService()
        log.configure(with: container.mainContext)
        let service = AutoPlanService(notificationScheduler: scheduler, eventLogService: log)
        service.config = AutoPlanConfig(dayStartHour: 9, dayEndHour: 21, horizonDays: 7, calendar: calendar)
        service.configure(with: container.mainContext, replanOnStartup: false)
        return (container, service)
    }

    @Test func onlyAuthorizedTasksCanMoveAndEventChangesInvalidatePreviews() async throws {
        let event = RhythmTask(title: "面试", windowStart: at(9), windowEnd: at(10), itemType: .event, movePolicy: .proposeOnly)
        let fixed = RhythmTask(title: "写报告", windowStart: at(10), windowEnd: at(11), itemType: .task, movePolicy: .fixed)
        let waiting = RhythmTask(title: "看书", itemType: .task, movePolicy: .proposeOnly)
        let auto = RhythmTask(title: "整理资料", itemType: .task, movePolicy: .automatic)
        let (container, service) = try planner([auto, waiting, fixed, event])
        let first = try #require(service.preview(now: at(9)))
        #expect(first.assignments.map(\.taskId) == [auto.id])
        #expect(try #require(first.assignments.first?.windowStart) >= at(11))
        #expect(event.recordEventOutcome(.cancelled, now: at(9)))
        let applied = await service.apply(first, now: at(9))
        #expect(!applied)
        let revised = try #require(service.preview(now: at(9)))
        #expect(revised.assignments.first?.windowStart == at(9))
        auto.movePolicy = .proposeOnly
        let revoked = await service.apply(revised, now: at(9))
        #expect(!revoked && auto.windowStart == nil && fixed.windowStart == at(10))
        #expect(try container.mainContext.fetchCount(FetchDescriptor<TaskScheduleChange>()) == 0)
    }

    @Test func earlyFocusBlocksRealWorkAndTheOriginalBooking() throws {
        let focus = RhythmTask(title: "提前开始", windowStart: at(15), windowEnd: at(16))
        focus.start()
        focus.openedAt = at(9)
        focus.totalActiveSeconds = 15 * 60
        let other = RhythmTask(title: "待排")
        let (container, service) = try planner([focus, other])
        let proposal = try #require(service.preview(now: at(9, 10)))
        let first = try #require(proposal.assignments.first?.windowStart)
        #expect(first >= at(9, 45))
        let store = BuddyStore(context: container.mainContext, defaults: UserDefaults(suiteName: UUID().uuidString)!, isolated: true)
        let availability = BuddyAvailability(store: store, tasks: [focus], from: at(9), now: at(9, 10))
        #expect(availability.conflict(start: at(9, 15), end: at(9, 30)) != nil)
        #expect(availability.conflict(start: at(15), end: at(15, 30)) != nil)
        focus.pausedAt = at(9, 10)
        #expect(focus.activeFocusBlock(now: at(9, 15)) == nil)
    }

    @Test func futureWindowsAreNeitherClearedNorPulledIntoThisWeek() async throws {
        let later = RhythmTask(title: "下周", windowStart: at(14, day: 25), windowEnd: at(15, day: 25))
        later.scheduleSource = .auto
        later.allowedWindows = [DateInterval(start: at(14, day: 25), end: at(17, day: 25))]
        let boundary = RhythmTask(title: "跨周", windowStart: at(0, day: 24), windowEnd: at(1, day: 24))
        boundary.scheduleSource = .auto
        let pending = RhythmTask(title: "只可下周安排")
        pending.allowedWindows = later.allowedWindows
        let current = RhythmTask(title: "本周")
        let (container, service) = try planner([later, boundary, pending, current])
        let proposal = try #require(service.preview(now: at(9)))
        #expect(proposal.assignments.map(\.taskId) == [current.id])
        let applied = await service.apply(proposal, now: at(9))
        #expect(applied && current.windowStart == at(9))
        #expect(later.windowStart == at(14, day: 25) && later.windowEnd == at(15, day: 25))
        #expect(boundary.windowStart == at(0, day: 24) && pending.windowStart == nil)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<TaskScheduleChange>()) == 1)
    }

    @Test func aBookingSpanningTheHorizonStillOccupiesItsVisiblePart() throws {
        let spanning = RhythmTask(title: "跨日", windowStart: at(20), windowEnd: at(1, day: 18))
        spanning.scheduleSource = .auto
        let current = RhythmTask(title: "今晚")
        current.allowedWindows = [DateInterval(start: at(20), end: at(21))]
        let (container, service) = try planner([spanning, current])
        service.config.horizonEnd = at(0, day: 18)
        let proposal = try #require(service.preview(now: at(9)))
        #expect(proposal.assignments.map(\.taskId) == [current.id])
        #expect(proposal.assignments.first?.issue == .noSlotInWindow)
        #expect(proposal.blockingIssues.isEmpty)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<TaskScheduleChange>()) == 0)
    }

    @Test func displacedFutureBookingRejectsTheEntireBatchBeforeAnyWrite() async throws {
        let scheduled = RhythmTask(title: "已安排", windowStart: at(10), windowEnd: at(10, 30))
        scheduled.scheduleSource = .auto
        scheduled.allowedWindows = [DateInterval(start: at(10), end: at(10, 30))]
        let urgent = RhythmTask(title: "高优先级")
        urgent.allowedWindows = scheduled.allowedWindows
        urgent.prioritizationRank = 1
        let (container, service) = try planner([scheduled, urgent])
        var writes = 0
        service.didApply = { _, _, _, _, _ in writes += 1 }
        let proposal = try #require(service.preview(now: at(9)))
        #expect(proposal.assignments.first(where: { $0.taskId == urgent.id })?.windowStart == at(10))
        #expect(proposal.blockingIssues[scheduled.id] == .noSlotInWindow)
        let applied = await service.apply(proposal, now: at(9))
        #expect(!applied && writes == 0 && service.lastAppliedProposal == nil)
        #expect(urgent.windowStart == nil)
        #expect(scheduled.windowStart == at(10) && scheduled.windowEnd == at(10, 30))
        #expect(scheduled.scheduleSource == .auto)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<TaskScheduleChange>()) == 0)
    }

    @Test func deadlineFailureBlocksOnlyWhenAnExistingCommitmentWouldBeLost() async throws {
        let task = RhythmTask(title: "旧安排", windowStart: at(10), windowEnd: at(10, 30))
        task.scheduleSource = .auto
        task.deadlineIsHard = true
        task.deadline = at(9, 15)
        let pending = RhythmTask(title: "待排")
        pending.deadlineIsHard = true
        pending.deadline = at(9, 15)
        let (container, service) = try planner([task, pending])
        let blocked = try #require(service.preview(now: at(9)))
        #expect(blocked.blockingIssues == [task.id: .deadlineConflict])
        let rejected = await service.apply(blocked, now: at(9))
        #expect(!rejected && task.windowStart == at(10))

        task.deadline = at(9, 30)
        try container.mainContext.save()
        let valid = try #require(service.preview(now: at(9)))
        #expect(valid.blockingIssues.isEmpty)
        let applied = await service.apply(valid, now: at(9))
        #expect(applied && task.windowStart == at(9) && task.windowEnd == at(9, 30))
        #expect(pending.windowStart == nil)
        let undone = await service.undo(valid, now: at(9))
        #expect(undone && task.windowStart == at(10) && task.windowEnd == at(10, 30))
    }
}
