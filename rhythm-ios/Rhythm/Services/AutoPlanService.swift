//
//  AutoPlanService.swift
//  Rhythm
//
//  Runs the auto-plan engine against the SwiftData store.
//  Debounces replan requests fired from task mutations, applies the
//  resulting window assignments, and broadcasts so every view model reloads.
//

import Foundation
import SwiftData

extension Notification.Name {
    /// Posted after the auto-planner changed task windows.
    static let rhythmPlanDidChange = Notification.Name("rhythmPlanDidChange")
}

@Observable
@MainActor
final class AutoPlanService {
    // MARK: - Dependencies

    private var modelContext: ModelContext?
    private let notificationScheduler: NotificationScheduler
    private let eventLogService: EventLogService
    private let calendarService: CalendarService?

    // MARK: - State

    private var pendingReplan: Task<Void, Never>?
    private var isApplying = false
    var enabled = true
    var config = AutoPlanConfig()
    var updateExportedEvents = false

    // MARK: - Initialization

    init(
        notificationScheduler: NotificationScheduler,
        eventLogService: EventLogService,
        calendarService: CalendarService? = nil
    ) {
        self.notificationScheduler = notificationScheduler
        self.eventLogService = eventLogService
        self.calendarService = calendarService
    }

    func configure(with modelContext: ModelContext) {
        self.modelContext = modelContext
        requestReplan() // Startup pass catches auto windows that went stale overnight
    }

    // MARK: - Replanning

    /// Debounced entry point; the only thing mutation call sites should use.
    func requestReplan() {
        pendingReplan?.cancel()
        pendingReplan = Task { [weak self] in
            try? await Task.sleep(nanoseconds: AppConfig.autoPlanDebounceMilliseconds * 1_000_000)
            guard !Task.isCancelled else { return }
            await self?.replanNow()
        }
    }

    func replanNow() async {
        guard enabled, let context = modelContext, !isApplying else { return }
        isApplying = true
        defer { isApplying = false }

        let now = Date()
        guard let horizonEnd = Calendar.current.date(
            byAdding: .day,
            value: AppConfig.autoPlanHorizonDays,
            to: now
        ) else { return }

        let doneRaw = TaskStatus.done.rawValue
        let descriptor = FetchDescriptor<RhythmTask>(
            predicate: #Predicate { $0.statusRaw != doneRaw }
        )
        guard let tasks = try? context.fetch(descriptor) else { return }

        var obstacles: [AutoPlanObstacle] = []
        var candidates: [AutoPlanCandidate] = []

        for task in tasks {
            if task.buddyInbox { continue }
            let estimatedMinutes = task.estimatedMinutes ?? AppConfig.autoPlanDefaultEstimatedMinutes

            if task.status == .inProgress {
                // The user is working on it right now; block out its time.
                let start = task.windowStart ?? now
                let end = task.windowEnd ?? start.addingTimeInterval(TimeInterval(estimatedMinutes * 60))
                appendObstacle(&obstacles, start: start, end: end, now: now, horizonEnd: horizonEnd)
                continue
            }

            if (task.scheduleSource == .manual || task.buddyConfirmed || task.buddyCalendarEntry), let start = task.windowStart {
                // Pinned by the user; overdue manual windows are respected and left alone.
                let end = task.windowEnd
                    ?? start.addingTimeInterval(TimeInterval((estimatedMinutes + task.bufferMinutes) * 60))
                appendObstacle(&obstacles, start: start, end: end, now: now, horizonEnd: horizonEnd)
                continue
            }

            // Unscheduled, or previously auto-scheduled (incl. overdue auto windows,
            // which get pulled forward by simply re-planning them).
            candidates.append(
                AutoPlanCandidate(
                    id: task.id,
                    rank: task.prioritizationRank,
                    prioritySortOrder: task.priority.sortOrder,
                    createdAt: task.createdAt,
                    estimatedMinutes: task.estimatedMinutes,
                    bufferMinutes: task.bufferMinutes,
                    deadline: task.deadline
                )
            )
        }

        if let calendarService {
            let taskEventIds = Set(tasks.compactMap(\.appleCalendarEventIdentifier))
            for event in calendarService.events(from: now, to: horizonEnd)
            where !taskEventIds.contains(event.id) {
                obstacles.append(AutoPlanObstacle(start: event.startDate, end: event.endDate))
            }
        }

        let assignments = AutoPlanEngine.plan(candidates: candidates, obstacles: obstacles, now: now, config: config)

        let tasksById = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        var changedTasks: [RhythmTask] = []

        for assignment in assignments {
            guard let task = tasksById[assignment.taskId],
                  task.windowStart != assignment.windowStart || task.windowEnd != assignment.windowEnd
            else { continue }

            let change = TaskScheduleChange(
                changeType: .rescheduled,
                previousWindowStart: task.windowStart,
                previousWindowEnd: task.windowEnd,
                newWindowStart: assignment.windowStart,
                newWindowEnd: assignment.windowEnd,
                reason: "auto_plan",
                wasUserInitiated: false
            )
            task.scheduleChanges?.append(change)

            task.windowStart = assignment.windowStart
            task.windowEnd = assignment.windowEnd
            task.scheduleSource = assignment.windowStart == nil ? .none : .auto
            task.markDirty()
            changedTasks.append(task)
        }

        guard !changedTasks.isEmpty else { return }
        try? context.save()

        let formatter = ISO8601DateFormatter()
        for task in changedTasks {
            await notificationScheduler.rescheduleNotifications(for: task)

            eventLogService.log(.windowChanged, taskId: task.id, metadata: [
                "source": "auto_plan",
                "new_start": task.windowStart.map { formatter.string(from: $0) } ?? "cleared"
            ])

            // Never create new calendar events for auto windows (replans would churn
            // the user's calendar), but keep already-exported events accurate.
            if updateExportedEvents, task.windowStart != nil,
               task.appleCalendarEventIdentifier != nil,
               let calendarService,
               calendarService.accessLevel.canWrite {
                try? calendarService.upsertCalendarEvent(for: task)
            }
        }
        try? context.save() // upsertCalendarEvent may touch appleCalendarSyncedAt

        NotificationCenter.default.post(name: .rhythmPlanDidChange, object: nil)
    }

    private func appendObstacle(
        _ obstacles: inout [AutoPlanObstacle],
        start: Date,
        end: Date,
        now: Date,
        horizonEnd: Date
    ) {
        guard end > now, start < horizonEnd else { return }
        obstacles.append(AutoPlanObstacle(start: max(start, now), end: min(end, horizonEnd)))
    }
}
