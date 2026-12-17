import Foundation

/// A fixed commitment, outside-calendar appointment, or another pending item
/// in a batch. Ranges are half open, so two back-to-back appointments fit.
struct BuddyBusyTime: Equatable {
    let title: String
    let start: Date
    let end: Date
}

struct BuddyAvailability {
    let busy: [BuddyBusyTime]
    private let config: AutoPlanConfig
    private let preferredGaps: [AutoPlanGap]
    private var taskID = UUID()
    private var inheritedWindows: [DateInterval] = []
    private var inheritedDeadline: Date?
    private var inheritedHardDeadline = false

    init(busy: [BuddyBusyTime], calendar: Calendar = .current, openMinute: Int,
         closeMinute: Int, protectLunch: Bool, lastDay: Date? = nil, preferredGaps: [AutoPlanGap] = []) {
        self.busy = busy.filter { $0.start < $0.end }.sorted { $0.start < $1.start }
        self.preferredGaps = preferredGaps
        config = AutoPlanConfig(dayStartHour: openMinute / 60, dayEndHour: closeMinute / 60,
                                calendar: calendar, startMinute: openMinute % 60, endMinute: closeMinute % 60,
                                protectLunch: protectLunch, transitionMinutes: AutoPlanConfig.buddyTransitionMinutes,
                                horizonEnd: lastDay)
    }

    @MainActor
    init(store: BuddyStore, tasks: [RhythmTask], from: Date,
         excluding id: UUID? = nil, extra: [BuddyBusyTime] = [], now: Date = .now) {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: from)
        let until = calendar.date(byAdding: .day, value: 8, to: day) ?? day
        var blocks = extra
        for task in tasks where task.id != id && task.status != .done {
            if let active = task.activeFocusBlock(now: now), active.start < until, active.end > day {
                blocks.append(BuddyBusyTime(title: task.title, start: active.start, end: active.end))
            }
            guard let start = task.windowStart else { continue }
            let end = task.windowEnd ?? start.addingTimeInterval(Double(task.buddyDurationMinutes) * 60)
            if start < until && end > day {
                blocks.append(BuddyBusyTime(title: task.title, start: start, end: end))
            }
        }
        if store.calendarEnabled && store.calendarService.accessLevel.canRead {
            let appointments = store.calendarService.events(from: day, to: until, checkingExportsOf: tasks)
            let local = CalendarService.unchangedExportIDs(for: tasks, in: appointments)
            for event in appointments where !local.contains(event.id) {
                blocks.append(BuddyBusyTime(title: event.title, start: event.startDate, end: event.endDate))
            }
        }
        let gaps = store.autoPlanService.preferredGaps(tasks.filter { $0.id != id }, now)
        self.init(busy: blocks, calendar: calendar, openMinute: store.openMinute,
                  closeMinute: store.closeMinute, protectLunch: store.protectLunch,
                  lastDay: until, preferredGaps: gaps)
        if let task = tasks.first(where: { $0.id == id }) {
            taskID = task.id
            inheritedWindows = task.allowedWindows
            inheritedDeadline = task.deadline
            inheritedHardDeadline = task.deadlineIsHard
        }
    }

    func conflict(start: Date, end: Date) -> BuddyBusyTime? {
        guard end > start else { return nil }
        return busy.first { $0.start < end && $0.end > start }
    }

    static func roundedUp(_ date: Date) -> Date {
        AutoPlanEngine.roundUpToFiveMinutes(date)
    }

    /// Omitting constraints inherits the selected task's restrictions. A newly
    /// confirmed range can replace the previous range during an explicit edit.
    func proposal(from start: Date, minutes: Int, preserveStart: Bool = false,
                  allowedWindows: [DateInterval]? = nil, deadline: Date? = nil,
                  deadlineIsHard: Bool? = nil) -> AutoPlanAssignment {
        var settings = config
        settings.preserveStart = preserveStart
        let candidate = AutoPlanCandidate(
            id: taskID, rank: nil, prioritySortOrder: 0, createdAt: start, estimatedMinutes: minutes,
            bufferMinutes: 0, deadline: deadline ?? inheritedDeadline, allowedWindows: allowedWindows ?? inheritedWindows,
            deadlineIsHard: deadlineIsHard ?? inheritedHardDeadline
        )
        let blocks = busy.map { AutoPlanObstacle(start: $0.start, end: $0.end) }
        return AutoPlanEngine.plan(candidates: [candidate], obstacles: blocks, now: start,
                                   config: settings, preferredGaps: preferredGaps)[0]
    }

    /// Automatic suggestions follow the user's working hours. An explicit edit
    /// outside them remains possible, but is still checked against commitments.
    func available(from start: Date, minutes: Int, preserveStart: Bool = false,
                   allowedWindows: [DateInterval]? = nil, deadline: Date? = nil,
                   deadlineIsHard: Bool? = nil) -> Date? {
        proposal(from: start, minutes: minutes, preserveStart: preserveStart,
                 allowedWindows: allowedWindows, deadline: deadline, deadlineIsHard: deadlineIsHard).windowStart
    }
}

extension RhythmTask {
    var buddyDurationMinutes: Int {
        if let duration = windowDuration, duration > 0 {
            return max(1, Int((duration / 60).rounded()))
        }
        return max(1, estimatedMinutes ?? AppConfig.autoPlanDefaultEstimatedMinutes)
    }
}
