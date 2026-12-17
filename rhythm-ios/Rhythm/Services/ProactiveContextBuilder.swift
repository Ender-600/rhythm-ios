import Foundation
import SwiftData

@MainActor
enum ProactiveContextBuilder {
    static func review(_ task: RhythmTask, now: Date, reviewedAt: Date?) -> ProactiveTrigger? {
        guard !task.buddyAllDay, !task.buddyCalendarEntry, task.priority == .urgent || task.isInterview,
              task.status == .done, task.skippedAt == nil, let completed = task.completedAt,
              completed <= now, now.timeIntervalSince(completed) < 3600,
              reviewedAt.map({ $0 < completed }) ?? true else { return nil }
        return ProactiveTrigger(topic: .reflection, taskID: task.id, occurrence: completed)
    }

    static func repeatedDelay(_ task: RhythmTask, now: Date, since reset: Date) -> ProactiveTrigger? {
        guard task.status == .notStarted, !task.buddyAllDay, !task.buddyCalendarEntry,
              let changes = task.scheduleChanges, changes.count >= 3 else { return nil }
        // Only explicit task snoozes count. A restore cancels the corresponding
        // previous change, not an unrelated snooze or an alert-only delay.
        var effective: [TaskScheduleChange] = []
        var seen = Set<UUID>()
        for change in changes.sorted(by: { $0.changedAt < $1.changedAt })
        where change.wasUserInitiated && change.changedAt > reset && change.changedAt <= now && seen.insert(change.id).inserted {
            if change.changeType == .restored {
                if let last = effective.last, last.previousWindowStart == change.newWindowStart,
                   last.newWindowStart == change.previousWindowStart {
                    effective.removeLast()
                }
            } else if change.changeType == .cancelled {
                effective.removeAll()
            } else {
                effective.append(change)
            }
        }
        let delays = effective.filter { change in
            guard change.changeType == .snoozed, let from = change.previousWindowStart,
                  let to = change.newWindowStart else { return false }
            return to > from
        }
        let threshold = delays.count / 3 * 3
        guard threshold > 0 else { return nil }
        let trigger = ProactiveTrigger(topic: .repeatedDelay, taskID: task.id, occurrence: delays[threshold - 1].changedAt)
        return now < trigger.expiresAt ? trigger : nil
    }

    static func snapshot(store: BuddyStore, tasks: [RhythmTask], now: Date) -> (ProactiveContext, [ProactiveTrigger]) {
        var context = ProactiveContext(now: now, enabled: store.checkIn, quietDate: store.quietDate,
                                       muteStart: store.muteStart, muteEnd: store.muteEnd,
                                       focusing: tasks.contains { $0.status == .inProgress })
        guard context.enabled, store.quietDate.map({ !context.calendar.isDate($0, inSameDayAs: now) }) ?? true
        else { return (context, []) }
        let reset = store.proactiveCoordinator.clearedAt
        var triggers = tasks.compactMap { repeatedDelay($0, now: now, since: reset) }
        let reviews = tasks.compactMap { review($0, now: now, reviewedAt: nil) }
        if !reviews.isEmpty {
            let cutoff = now.addingTimeInterval(-3600)
            var request = FetchDescriptor<BuddyNote>(predicate: #Predicate { $0.date >= cutoff })
            request.propertiesToFetch = [\.date, \.relatedID]
            if let notes = try? store.context.fetch(request) {
                triggers += reviews.filter { candidate in
                    candidate.taskID.uuidString != store.lastGreeting &&
                    !notes.contains { $0.relatedID == candidate.taskID && $0.date >= candidate.occurrence }
                }
            }
        }
        let horizon = now.addingTimeInterval(86400)
        let urgent = tasks.filter {
            $0.status == .notStarted && !$0.buddyAllDay && !$0.buddyCalendarEntry && $0.deadlineIsHard &&
            ($0.deadline.map { $0 > now && $0 <= horizon } ?? false)
        }
        guard !urgent.isEmpty || !triggers.isEmpty else { return (context, []) }
        // Fetch EventKit once per evaluation, then discard titles and deduplicate
        // events exported by this app. Lack of access never causes a lock-screen alert.
        let events = store.calendarService.events(from: now, to: horizon, checkingExportsOf: tasks)
        let exported = CalendarService.unchangedExportIDs(for: tasks, in: events)
        let external = events.compactMap { event -> DateInterval? in
            guard !exported.contains(event.id), event.startDate < event.endDate else { return nil }
            return DateInterval(start: event.startDate, end: event.endDate)
        }
        let scheduled = tasks.compactMap { task -> (UUID, DateInterval)? in
            guard task.status != .done, !task.buddyAllDay, !task.buddyInbox, let from = task.windowStart else { return nil }
            let to = task.windowEnd ?? from.addingTimeInterval(Double(task.buddyDurationMinutes) * 60)
            guard from < to, from < horizon, to > now else { return nil }
            return (task.id, DateInterval(start: from, end: to))
        }
        context.busy = external + scheduled.map { $0.1 }
        for task in urgent {
            guard let due = task.deadline else { continue }
            let occupied = external + scheduled.compactMap { $0.0 == task.id ? nil : $0.1 }
            let availability = BuddyAvailability(
                busy: occupied.map { BuddyBusyTime(title: "", start: $0.start, end: $0.end) },
                openMinute: store.openMinute, closeMinute: store.closeMinute, protectLunch: store.protectLunch
            )
            if let slot = scheduled.first(where: { $0.0 == task.id })?.1,
               slot.start >= now, slot.end <= due, availability.conflict(start: slot.start, end: slot.end) == nil { continue }
            if availability.available(from: now, minutes: task.buddyDurationMinutes,
                                      allowedWindows: task.allowedWindows, deadline: due, deadlineIsHard: true) == nil {
                triggers.append(ProactiveTrigger(topic: .deadline, taskID: task.id, occurrence: due))
            }
        }
        return (context, triggers)
    }
}

extension BuddyStore {
    var proactiveCoordinator: ProactiveCoordinator { ProactiveCoordinator(defaults: defaults) }
}
