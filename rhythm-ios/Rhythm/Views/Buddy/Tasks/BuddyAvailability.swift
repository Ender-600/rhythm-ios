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
    private let calendar: Calendar
    private let openMinute: Int
    private let closeMinute: Int
    private let protectLunch: Bool
    private let lastDay: Date?

    init(busy: [BuddyBusyTime], calendar: Calendar = .current, openMinute: Int,
         closeMinute: Int, protectLunch: Bool, lastDay: Date? = nil) {
        self.busy = busy.filter { $0.start < $0.end }.sorted { $0.start < $1.start }
        self.calendar = calendar
        self.openMinute = openMinute
        self.closeMinute = closeMinute
        self.protectLunch = protectLunch
        self.lastDay = lastDay
    }

    @MainActor
    init(store: BuddyStore, tasks: [RhythmTask], from: Date,
         excluding id: UUID? = nil, extra: [BuddyBusyTime] = []) {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: from)
        let until = calendar.date(byAdding: .day, value: 8, to: day) ?? day
        var blocks = extra
        for task in tasks where task.id != id && task.status != .done {
            guard let start = task.windowStart else { continue }
            let end = task.windowEnd ?? start.addingTimeInterval(Double(task.buddyDurationMinutes) * 60)
            if start < until && end > day {
                blocks.append(BuddyBusyTime(title: task.title, start: start, end: end))
            }
        }
        if store.calendarEnabled && store.calendarService.accessLevel.canRead {
            let local = Set(tasks.compactMap(\.appleCalendarEventIdentifier))
            let appointments = store.calendarService.events(from: day, to: until)
            for event in appointments where !local.contains(event.id) {
                blocks.append(BuddyBusyTime(title: event.title, start: event.startDate, end: event.endDate))
            }
        }
        self.init(busy: blocks, calendar: calendar, openMinute: store.openMinute,
                  closeMinute: store.closeMinute, protectLunch: store.protectLunch, lastDay: until)
    }

    func conflict(start: Date, end: Date) -> BuddyBusyTime? {
        guard end > start else { return nil }
        return busy.first { $0.start < end && $0.end > start }
    }

    static func roundedUp(_ date: Date) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 300).rounded(.up) * 300)
    }

    private func wallClock(_ minute: Int, day: Date) -> Date? {
        if minute == 1_440 { return calendar.date(byAdding: .day, value: 1, to: day) }
        guard (0..<1_440).contains(minute) else { return nil }
        return calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day)
    }

    /// Automatic suggestions follow the user's working hours. An explicit edit
    /// outside them remains possible, but is still checked against commitments.
    func available(from start: Date, minutes: Int, preserveStart: Bool = false) -> Date? {
        guard minutes > 0, openMinute < closeMinute else { return nil }
        let length = Double(minutes) * 60
        let initial = calendar.startOfDay(for: start)
        for offset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: initial),
                  let lower = wallClock(openMinute, day: day),
                  let upper = wallClock(closeMinute, day: day),
                  lastDay.map({ upper <= $0 }) ?? true else { continue }
            let lunchStart = wallClock(720, day: day)
            let lunchEnd = wallClock(780, day: day)
            var cursor = preserveStart ? max(start, lower) : Self.roundedUp(max(start, lower))
            while cursor.addingTimeInterval(length) <= upper {
                let end = cursor.addingTimeInterval(length)
                if protectLunch, let lunchStart, let lunchEnd, cursor < lunchEnd, end > lunchStart {
                    cursor = lunchEnd
                    continue
                }
                if let other = conflict(start: cursor, end: end) {
                    cursor = Self.roundedUp(other.end.addingTimeInterval(300))
                    continue
                }
                return cursor
            }
        }
        return nil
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
