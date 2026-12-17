//
//  AutoPlanEngineTests.swift
//  RhythmTests
//
//  Unit tests for the pure greedy bin-packing scheduler
//

import Testing
import Foundation
@testable import Rhythm

@Suite("Auto Plan Engine Tests")
struct AutoPlanEngineTests {

    // MARK: - Fixtures

    /// Fixed gregorian calendar in GMT so results don't depend on the test machine.
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "GMT")!
        return calendar
    }()

    private var config: AutoPlanConfig {
        AutoPlanConfig(
            dayStartHour: 8,
            dayEndHour: 22,
            horizonDays: 7,
            defaultEstimatedMinutes: 30,
            calendar: calendar
        )
    }

    /// July 14, 2026 is a Tuesday.
    private func date(day: Int = 14, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 7, day: day, hour: hour, minute: minute))!
    }

    private func candidate(
        id: UUID = UUID(),
        rank: Double? = nil,
        prioritySortOrder: Int = 1,
        createdAt: Date? = nil,
        estimatedMinutes: Int? = 30,
        bufferMinutes: Int = 15,
        deadline: Date? = nil
    ) -> AutoPlanCandidate {
        AutoPlanCandidate(
            id: id,
            rank: rank,
            prioritySortOrder: prioritySortOrder,
            createdAt: createdAt ?? date(hour: 6),
            estimatedMinutes: estimatedMinutes,
            bufferMinutes: bufferMinutes,
            deadline: deadline
        )
    }

    private func assignment(for id: UUID, in assignments: [AutoPlanAssignment]) -> AutoPlanAssignment? {
        assignments.first { $0.taskId == id }
    }

    // MARK: - Ordering & Buffer

    @Test("Tasks are placed in rank order with buffer gaps")
    func rankOrderWithBuffer() {
        let first = UUID()
        let second = UUID()
        let assignments = AutoPlanEngine.plan(
            candidates: [
                candidate(id: second, rank: 1, estimatedMinutes: 30),
                candidate(id: first, rank: 0, estimatedMinutes: 60)
            ],
            obstacles: [],
            now: date(hour: 7),
            config: config
        )

        // Rank 0 gets 8:00-9:00; rank 1 starts after the 15-minute buffer.
        #expect(assignment(for: first, in: assignments)?.windowStart == date(hour: 8))
        #expect(assignment(for: first, in: assignments)?.windowEnd == date(hour: 9))
        #expect(assignment(for: second, in: assignments)?.windowStart == date(hour: 9, minute: 15))
        #expect(assignment(for: second, in: assignments)?.windowEnd == date(hour: 9, minute: 45))
    }

    @Test("Nil ranks sort last, ordered by priority then creation time")
    func nilRankOrdering() {
        let ranked = UUID()
        let urgentUnranked = UUID()
        let olderNormalUnranked = UUID()
        let newerNormalUnranked = UUID()

        let assignments = AutoPlanEngine.plan(
            candidates: [
                candidate(id: newerNormalUnranked, rank: nil, prioritySortOrder: 1, createdAt: date(hour: 5)),
                candidate(id: urgentUnranked, rank: nil, prioritySortOrder: 0, createdAt: date(hour: 6)),
                candidate(id: ranked, rank: 3, prioritySortOrder: 2, createdAt: date(hour: 7)),
                candidate(id: olderNormalUnranked, rank: nil, prioritySortOrder: 1, createdAt: date(hour: 4))
            ],
            obstacles: [],
            now: date(hour: 7),
            config: config
        )

        let starts = [ranked, urgentUnranked, olderNormalUnranked, newerNormalUnranked]
            .compactMap { assignment(for: $0, in: assignments)?.windowStart }
        #expect(starts == starts.sorted())
    }

    // MARK: - Obstacles

    @Test("Overlapping obstacles merge and push placement past them")
    func obstacleAvoidance() {
        let id = UUID()
        let assignments = AutoPlanEngine.plan(
            candidates: [candidate(id: id, rank: 0, estimatedMinutes: 60)],
            obstacles: [
                AutoPlanObstacle(start: date(hour: 8), end: date(hour: 9, minute: 30)),
                AutoPlanObstacle(start: date(hour: 9), end: date(hour: 10))
            ],
            now: date(hour: 7),
            config: config
        )

        #expect(assignment(for: id, in: assignments)?.windowStart == date(hour: 10))
        #expect(assignment(for: id, in: assignments)?.windowEnd == date(hour: 11))
    }

    // MARK: - Deadlines

    @Test("Deadline is honored when a fitting slot exists")
    func deadlineFit() {
        let big = UUID()
        let deadlined = UUID()
        let assignments = AutoPlanEngine.plan(
            candidates: [
                candidate(id: big, rank: 0, estimatedMinutes: 120),
                candidate(id: deadlined, rank: 1, estimatedMinutes: 30, deadline: date(hour: 11))
            ],
            obstacles: [],
            now: date(hour: 7),
            config: config
        )

        // Big takes 8:00-10:00 (+buffer to 10:15); deadlined fits 10:15-10:45 <= 11:00.
        let placed = assignment(for: deadlined, in: assignments)
        #expect(placed?.windowStart == date(hour: 10, minute: 15))
        #expect(placed?.windowEnd != nil)
        #expect(placed!.windowEnd! <= date(hour: 11))
    }

    @Test("Unmeetable deadline falls back to earliest available slot")
    func deadlineFallback() {
        let id = UUID()
        let assignments = AutoPlanEngine.plan(
            candidates: [candidate(id: id, rank: 0, estimatedMinutes: 60, deadline: date(hour: 12))],
            obstacles: [AutoPlanObstacle(start: date(hour: 8), end: date(hour: 22))], // today fully blocked
            now: date(hour: 7),
            config: config
        )

        // Can't end before today's noon deadline; earliest possible is tomorrow 8:00.
        #expect(assignment(for: id, in: assignments)?.windowStart == date(day: 15, hour: 8))
    }

    // MARK: - Capacity Limits

    @Test("Task that fits nowhere in the horizon stays unscheduled")
    func overflowStaysUnscheduled() {
        let id = UUID()
        let fullWeek = AutoPlanObstacle(start: date(hour: 0), end: date(day: 22, hour: 0))
        let assignments = AutoPlanEngine.plan(
            candidates: [candidate(id: id, rank: 0)],
            obstacles: [fullWeek],
            now: date(hour: 7),
            config: config
        )

        #expect(assignment(for: id, in: assignments) == AutoPlanAssignment(taskId: id, windowStart: nil, windowEnd: nil))
    }

    @Test("Task longer than any single day never fits")
    func oversizedTaskStaysUnscheduled() {
        let id = UUID()
        let assignments = AutoPlanEngine.plan(
            candidates: [candidate(id: id, rank: 0, estimatedMinutes: 15 * 60)], // 15h > 14h day
            obstacles: [],
            now: date(hour: 7),
            config: config
        )

        #expect(assignment(for: id, in: assignments)?.windowStart == nil)
    }

    // MARK: - Time Boundaries

    @Test("Placement never starts before now, rounded up to five minutes")
    func nowClamping() {
        let id = UUID()
        let assignments = AutoPlanEngine.plan(
            candidates: [candidate(id: id, rank: 0)],
            obstacles: [],
            now: date(hour: 13, minute: 37),
            config: config
        )

        #expect(assignment(for: id, in: assignments)?.windowStart == date(hour: 13, minute: 40))
    }

    @Test("Task that can't finish today rolls to next morning")
    func dayBoundaryRollover() {
        let id = UUID()
        let assignments = AutoPlanEngine.plan(
            candidates: [candidate(id: id, rank: 0, estimatedMinutes: 120)],
            obstacles: [],
            now: date(hour: 20, minute: 30), // only 90 min left before 22:00
            config: config
        )

        #expect(assignment(for: id, in: assignments)?.windowStart == date(day: 15, hour: 8))
        #expect(assignment(for: id, in: assignments)?.windowEnd == date(day: 15, hour: 10))
    }

    @Test("Late-night replan starts tomorrow morning")
    func lateNightStartsTomorrow() {
        let id = UUID()
        let assignments = AutoPlanEngine.plan(
            candidates: [candidate(id: id, rank: 0)],
            obstacles: [],
            now: date(hour: 22, minute: 30),
            config: config
        )

        #expect(assignment(for: id, in: assignments)?.windowStart == date(day: 15, hour: 8))
    }

    // MARK: - Defaults

    @Test("Nil estimate defaults to 30 minutes")
    func nilEstimateDefault() {
        let id = UUID()
        let assignments = AutoPlanEngine.plan(
            candidates: [candidate(id: id, rank: 0, estimatedMinutes: nil)],
            obstacles: [],
            now: date(hour: 7),
            config: config
        )

        let placed = assignment(for: id, in: assignments)
        #expect(placed?.windowStart == date(hour: 8))
        #expect(placed?.windowEnd == date(hour: 8, minute: 30))
    }
}
