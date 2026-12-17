//
//  AutoPlanEngine.swift
//  Rhythm
//
//  Pure greedy bin-packing scheduler.
//  Places candidate tasks into free slots of the planning horizon,
//  ordered by prioritization rank. No SwiftData/EventKit dependencies
//  so the algorithm is fully unit-testable.
//

import Foundation

struct AutoPlanConfig {
    var dayStartHour: Int = AppConfig.planningDayStartHour
    var dayEndHour: Int = AppConfig.planningDayEndHour
    var horizonDays: Int = AppConfig.autoPlanHorizonDays
    var defaultEstimatedMinutes: Int = AppConfig.autoPlanDefaultEstimatedMinutes
    var calendar: Calendar = .current
    var startMinute = 0
    var endMinute = 0
    var protectLunch = false
}

struct AutoPlanCandidate {
    let id: UUID
    let rank: Double?
    let prioritySortOrder: Int
    let createdAt: Date
    let estimatedMinutes: Int?
    let bufferMinutes: Int
    let deadline: Date?
}

struct AutoPlanObstacle {
    let start: Date
    let end: Date
}

struct AutoPlanAssignment: Equatable {
    let taskId: UUID
    /// nil window means the task does not fit anywhere in the horizon.
    let windowStart: Date?
    let windowEnd: Date?
}

enum AutoPlanEngine {
    /// Slot fragments shorter than this are discarded.
    private static let minimumFragment: TimeInterval = 5 * 60

    static func plan(
        candidates: [AutoPlanCandidate],
        obstacles: [AutoPlanObstacle],
        now: Date,
        config: AutoPlanConfig = AutoPlanConfig()
    ) -> [AutoPlanAssignment] {
        let blocked = merge(obstacles.map { (start: $0.start, end: $0.end) })
        var freeSlots = subtract(blocked, from: horizonSlots(now: now, config: config))

        var assignments: [AutoPlanAssignment] = []
        for candidate in sortCandidates(candidates) {
            let minutes = candidate.estimatedMinutes ?? config.defaultEstimatedMinutes
            let duration = TimeInterval(max(1, minutes) * 60)

            var placement = firstFit(in: freeSlots, duration: duration, latestEnd: candidate.deadline)
            if placement == nil, candidate.deadline != nil {
                // Deadline can't be met anywhere; schedule as early as possible instead.
                placement = firstFit(in: freeSlots, duration: duration, latestEnd: nil)
            }

            guard let placed = placement else {
                assignments.append(AutoPlanAssignment(taskId: candidate.id, windowStart: nil, windowEnd: nil))
                continue
            }

            assignments.append(
                AutoPlanAssignment(taskId: candidate.id, windowStart: placed.start, windowEnd: placed.end)
            )

            let occupiedEnd = placed.end.addingTimeInterval(TimeInterval(max(0, candidate.bufferMinutes) * 60))
            freeSlots = subtract([(start: placed.start, end: occupiedEnd)], from: freeSlots)
        }
        return assignments
    }

    // MARK: - Ordering

    private static func sortCandidates(_ candidates: [AutoPlanCandidate]) -> [AutoPlanCandidate] {
        candidates.sorted { lhs, rhs in
            switch (lhs.rank, rhs.rank) {
            case let (lhsRank?, rhsRank?) where lhsRank != rhsRank:
                return lhsRank < rhsRank
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            default:
                if lhs.prioritySortOrder != rhs.prioritySortOrder {
                    return lhs.prioritySortOrder < rhs.prioritySortOrder
                }
                return lhs.createdAt < rhs.createdAt
            }
        }
    }

    // MARK: - Interval Arithmetic

    private typealias Interval = (start: Date, end: Date)

    private static func horizonSlots(now: Date, config: AutoPlanConfig) -> [Interval] {
        let anchor = roundUpToFiveMinutes(now)
        let calendar = config.calendar
        var slots: [Interval] = []

        for day in 0..<max(1, config.horizonDays) {
            guard let dayDate = calendar.date(byAdding: .day, value: day, to: calendar.startOfDay(for: anchor)),
                  let dayStart = calendar.date(bySettingHour: config.dayStartHour, minute: config.startMinute, second: 0, of: dayDate),
                  let dayEnd = calendar.date(bySettingHour: config.dayEndHour, minute: config.endMinute, second: 0, of: dayDate)
            else { continue }

            let lower = max(dayStart, anchor)
            if config.protectLunch,
               let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: dayDate),
               let after = calendar.date(bySettingHour: 13, minute: 0, second: 0, of: dayDate) {
                if lower < min(noon, dayEnd) { slots.append((lower, min(noon, dayEnd))) }
                if max(lower, after) < dayEnd { slots.append((max(lower, after), dayEnd)) }
            } else if lower < dayEnd {
                slots.append((start: lower, end: dayEnd))
            }
        }
        return slots
    }

    private static func roundUpToFiveMinutes(_ date: Date) -> Date {
        let interval: TimeInterval = 5 * 60
        let rounded = (date.timeIntervalSinceReferenceDate / interval).rounded(.up) * interval
        return Date(timeIntervalSinceReferenceDate: rounded)
    }

    /// Coalesce overlapping/adjacent intervals into a sorted, disjoint list.
    private static func merge(_ intervals: [Interval]) -> [Interval] {
        let sorted = intervals
            .filter { $0.start < $0.end }
            .sorted { $0.start < $1.start }

        var merged: [Interval] = []
        for interval in sorted {
            if var last = merged.last, interval.start <= last.end {
                last.end = max(last.end, interval.end)
                merged[merged.count - 1] = last
            } else {
                merged.append(interval)
            }
        }
        return merged
    }

    /// Remove `blocked` (sorted, disjoint) from `slots` (sorted, disjoint),
    /// dropping fragments shorter than `minimumFragment`.
    private static func subtract(_ blocked: [Interval], from slots: [Interval]) -> [Interval] {
        guard !blocked.isEmpty else { return slots }

        var result: [Interval] = []
        for slot in slots {
            var cursor = slot.start
            for obstacle in blocked {
                if obstacle.end <= cursor || obstacle.start >= slot.end { continue }
                if obstacle.start > cursor {
                    result.append((start: cursor, end: obstacle.start))
                }
                cursor = max(cursor, obstacle.end)
                if cursor >= slot.end { break }
            }
            if cursor < slot.end {
                result.append((start: cursor, end: slot.end))
            }
        }
        return result.filter { $0.end.timeIntervalSince($0.start) >= minimumFragment }
    }

    private static func firstFit(in slots: [Interval], duration: TimeInterval, latestEnd: Date?) -> Interval? {
        for slot in slots {
            let end = slot.start.addingTimeInterval(duration)
            guard end <= slot.end else { continue }
            if let latestEnd, end > latestEnd { continue }
            return (start: slot.start, end: end)
        }
        return nil
    }
}
