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

struct AutoPlanConfig: Equatable {
    var dayStartHour: Int = AppConfig.planningDayStartHour
    var dayEndHour: Int = AppConfig.planningDayEndHour
    var horizonDays: Int = AppConfig.autoPlanHorizonDays
    var defaultEstimatedMinutes: Int = AppConfig.autoPlanDefaultEstimatedMinutes
    var calendar: Calendar = .current
    var startMinute = 0
    var endMinute = 0
    var protectLunch = false
    var preserveStart = false
    var transitionMinutes = 0
    var horizonEnd: Date?

    static let buddyTransitionMinutes = 5
}

struct AutoPlanCandidate: Equatable {
    let id: UUID
    let rank: Double?
    let prioritySortOrder: Int
    let createdAt: Date
    let estimatedMinutes: Int?
    let bufferMinutes: Int
    let deadline: Date?
    var allowedWindows: [DateInterval] = []
    var deadlineIsHard = false
    var previousStart: Date?
    var previousEnd: Date?
}

struct AutoPlanObstacle: Equatable {
    let start: Date
    let end: Date
}

/// An optional recovery period anchored to an event's planned or actual end.
struct AutoPlanGap: Equatable {
    let preferenceID: UUID
    let start: Date
    let minutes: Int

    var end: Date { start.addingTimeInterval(Double(max(0, minutes)) * 60) }
}

enum AutoPlanIssue: Equatable {
    case noSlotInWindow
    case deadlineConflict
    case late
}

struct AutoPlanAssignment: Equatable {
    let taskId: UUID
    /// nil window means the task does not fit anywhere in the horizon.
    let windowStart: Date?
    let windowEnd: Date?
    let issue: AutoPlanIssue?
    let preferenceIDs: [UUID]

    init(taskId: UUID, windowStart: Date?, windowEnd: Date?,
         issue: AutoPlanIssue? = nil, preferenceIDs: [UUID] = []) {
        self.taskId = taskId
        self.windowStart = windowStart
        self.windowEnd = windowEnd
        self.issue = issue ?? (windowStart == nil ? .noSlotInWindow : nil)
        self.preferenceIDs = preferenceIDs
    }
}

enum AutoPlanEngine {
    static func plan(
        candidates: [AutoPlanCandidate],
        obstacles: [AutoPlanObstacle],
        now: Date,
        config: AutoPlanConfig = AutoPlanConfig(),
        preferredGaps: [AutoPlanGap] = []
    ) -> [AutoPlanAssignment] {
        let blocked = merge(obstacles.map { (start: $0.start, end: $0.end) })
        var freeSlots = horizonSlots(now: now, config: config)

        var assignments: [AutoPlanAssignment] = []
        for candidate in sortCandidates(candidates) {
            let allowed = intersect(freeSlots, with: candidate.allowedWindows)
            let slots = subtract(blocked, from: allowed, transitionMinutes: config.transitionMinutes)
            let result = assign(candidate, within: slots, config: config, preferredGaps: preferredGaps)
            assignments.append(result)

            guard let start = result.windowStart, let end = result.windowEnd else { continue }
            let occupiedEnd = end.addingTimeInterval(Double(max(0, candidate.bufferMinutes)) * 60)
            freeSlots = subtract([(start: start, end: occupiedEnd)], from: freeSlots)
        }
        return assignments
    }

    private static func assign(_ candidate: AutoPlanCandidate, within slots: [Interval],
                               config: AutoPlanConfig, preferredGaps: [AutoPlanGap]) -> AutoPlanAssignment {
        let minutes = candidate.estimatedMinutes ?? config.defaultEstimatedMinutes
        let duration = Double(minutes) * 60
        let available = slots.filter { duration > 0 && $0.end.timeIntervalSince($0.start) >= duration }
        guard let earliest = available.first else {
            return AutoPlanAssignment(taskId: candidate.id, windowStart: nil, windowEnd: nil)
        }

        let deadline = candidate.deadline ?? .distantFuture
        let timely = available.compactMap { slot -> Interval? in
            let end = min(slot.end, deadline)
            return end.timeIntervalSince(slot.start) >= duration ? (slot.start, end) : nil
        }
        if timely.isEmpty {
            if candidate.deadlineIsHard {
                return AutoPlanAssignment(taskId: candidate.id, windowStart: nil, windowEnd: nil,
                                          issue: .deadlineConflict)
            }
            return AutoPlanAssignment(taskId: candidate.id, windowStart: earliest.start,
                                      windowEnd: earliest.start.addingTimeInterval(duration), issue: .late)
        }

        // Preserve a feasible existing slot. Equal movement costs favor the earlier slot.
        let anchor = candidate.previousStart ?? earliest.start
        let baseline = timely.map { max($0.start, min(anchor, $0.end.addingTimeInterval(-duration))) }
            .min { abs($0.timeIntervalSince(anchor)) < abs($1.timeIntervalSince(anchor)) } ?? earliest.start
        let end = baseline.addingTimeInterval(duration)
        let original = AutoPlanAssignment(taskId: candidate.id, windowStart: baseline, windowEnd: end)
        let affected = preferredGaps.filter { $0.minutes > 0 && $0.start < end && $0.end > baseline }
        guard !affected.isEmpty else { return original }

        // A recovery preference may only delay this task. Never pull it before the event,
        // violate its deadline, or discard the last available slot for a soft preference.
        let rests = merge(preferredGaps.map { ($0.start, $0.end) })
        for slot in subtract(rests, from: timely) {
            let start = max(baseline, slot.start)
            let finish = start.addingTimeInterval(duration)
            guard finish <= slot.end else { continue }
            let used = Set(affected.map(\.preferenceID)).sorted { $0.uuidString < $1.uuidString }
            return AutoPlanAssignment(taskId: candidate.id, windowStart: start, windowEnd: finish,
                                      preferenceIDs: used)
        }
        return original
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
                if lhs.deadline != rhs.deadline {
                    return (lhs.deadline ?? .distantFuture) < (rhs.deadline ?? .distantFuture)
                }
                if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
                return lhs.id.uuidString < rhs.id.uuidString
            }
        }
    }

    // MARK: - Interval Arithmetic

    private typealias Interval = (start: Date, end: Date)

    private static func horizonSlots(now: Date, config: AutoPlanConfig) -> [Interval] {
        let anchor = config.preserveStart ? now : roundUpToFiveMinutes(now)
        let calendar = config.calendar
        var slots: [Interval] = []

        for day in 0..<max(1, config.horizonDays) {
            guard let dayDate = calendar.date(byAdding: .day, value: day, to: calendar.startOfDay(for: anchor)),
                  let dayStart = calendar.date(bySettingHour: config.dayStartHour, minute: config.startMinute, second: 0, of: dayDate),
                  let dayEnd = config.dayEndHour == 24 && config.endMinute == 0
                      ? calendar.date(byAdding: .day, value: 1, to: dayDate)
                      : calendar.date(bySettingHour: config.dayEndHour, minute: config.endMinute, second: 0, of: dayDate),
                  dayEnd <= (config.horizonEnd ?? .distantFuture)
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

    static func roundUpToFiveMinutes(_ date: Date) -> Date {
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

    private static func intersect(_ slots: [Interval], with windows: [DateInterval]) -> [Interval] {
        guard !windows.isEmpty else { return slots }
        let allowed = merge(windows.map { ($0.start, $0.end) })
        return slots.flatMap { slot in
            allowed.compactMap { window -> Interval? in
                let from = max(slot.start, window.start)
                let to = min(slot.end, window.end)
                return from < to ? (from, to) : nil
            }
        }
    }

    /// Only add a transition when searching past an actual conflict. An appointment
    /// ending exactly at the allowed start leaves that start available.
    private static func subtract(_ blocked: [Interval], from slots: [Interval],
                                 transitionMinutes: Int = 0) -> [Interval] {
        guard !blocked.isEmpty else { return slots }

        var result: [Interval] = []
        for slot in slots {
            var cursor = slot.start
            for obstacle in blocked {
                if obstacle.end <= cursor || obstacle.start >= slot.end { continue }
                if obstacle.start > cursor {
                    result.append((start: cursor, end: obstacle.start))
                }
                cursor = transitionMinutes > 0
                    ? roundUpToFiveMinutes(obstacle.end.addingTimeInterval(Double(transitionMinutes) * 60))
                    : obstacle.end
                if cursor >= slot.end { break }
            }
            if cursor < slot.end {
                result.append((start: cursor, end: slot.end))
            }
        }
        return result
    }
}
