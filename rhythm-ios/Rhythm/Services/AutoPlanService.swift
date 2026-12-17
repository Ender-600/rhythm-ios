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

extension RhythmTask {
    /// A focus session may have started earlier or later than the saved window.
    /// Keep the booked slot as well as the remaining active work unavailable.
    func activeFocusBlock(now: Date) -> DateInterval? {
        guard status == .inProgress, pausedAt == nil, let openedAt, openedAt <= now else { return nil }
        let remaining = Double(buddyDurationMinutes) * 60 - totalActiveSeconds
        let projected = openedAt.addingTimeInterval(max(0, remaining))
        let end = max(projected, AutoPlanEngine.roundUpToFiveMinutes(now).addingTimeInterval(300))
        return DateInterval(start: openedAt, end: end)
    }
}

extension Notification.Name {
    /// Posted after the auto-planner changed task windows.
    static let rhythmPlanDidChange = Notification.Name("rhythmPlanDidChange")
}

/// Version the inputs by value so a preview can detect a newly busy calendar,
/// an edited task or a disabled preference without storing any private notes.
fileprivate struct AutoPlanRevision: Equatable {
    let config: AutoPlanConfig
    var candidates: [AutoPlanCandidate]
    let obstacles: [AutoPlanObstacle]
    let gaps: [AutoPlanGap]
}

struct AutoPlanProposal {
    let decisionID = UUID()
    let assignments: [AutoPlanAssignment]
    /// Unplaced commitments whose existing times are still in use. Other
    /// assignments may rely on taking those times, so the whole batch must wait.
    let blockingIssues: [UUID: AutoPlanIssue]
    fileprivate let baseRevision: AutoPlanRevision
    fileprivate let anchor: Date

    var previousSlots: [AutoPlanCandidate] { baseRevision.candidates }

    fileprivate var appliedRevision: AutoPlanRevision {
        var revision = baseRevision
        let results = Dictionary(uniqueKeysWithValues: assignments.map { ($0.taskId, $0) })
        for index in revision.candidates.indices {
            let result = results[revision.candidates[index].id]
            revision.candidates[index].previousStart = result?.windowStart
            revision.candidates[index].previousEnd = result?.windowEnd
        }
        return revision
    }
}

@Observable
@MainActor
final class AutoPlanService {
    // MARK: - Dependencies

    private var modelContext: ModelContext?
    private let notificationScheduler: NotificationScheduler
    private let eventLogService: EventLogService
    private let calendarService: CalendarService?
    var preferredGaps: ([RhythmTask], Date) -> [AutoPlanGap] = { _, _ in [] }
    var historyEstimate: (RhythmTask) -> Int? = { _ in nil }
    /// Task after the write, original proposal, pre-write slot, and whether this was an undo.
    var didApply: (RhythmTask, AutoPlanAssignment, Date?, Date?, Bool) -> Void = { _, _, _, _, _ in }

    // MARK: - State

    private var pendingReplan: Task<Void, Never>?
    private var isApplying = false
    private(set) var lastAppliedProposal: AutoPlanProposal?
    private(set) var pendingCalendarUpdates = Set<UUID>()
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

    func configure(with modelContext: ModelContext, replanOnStartup: Bool = true) {
        self.modelContext = modelContext
        if replanOnStartup { requestReplan() } // Catches auto windows that went stale overnight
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
        guard !isApplying else {
            requestReplan()
            return
        }
        let now = Date.now
        guard let proposal = preview(now: now) else { return }
        _ = await apply(proposal, now: now)
    }

    func preview(now: Date = .now) -> AutoPlanProposal? {
        guard enabled, let (revision, byID) = snapshot(now: now) else { return nil }
        let anchor = AutoPlanEngine.roundUpToFiveMinutes(now)
        let assignments = AutoPlanEngine.plan(
            candidates: revision.candidates, obstacles: revision.obstacles, now: anchor,
            config: revision.config, preferredGaps: revision.gaps
        )
        var blockingIssues: [UUID: AutoPlanIssue] = [:]
        for result in assignments where result.windowStart == nil {
            guard let task = byID[result.taskId], let start = task.windowStart else { continue }
            let estimate = task.estimatedMinutes ?? revision.config.defaultEstimatedMinutes
            let end = task.windowEnd ?? start.addingTimeInterval(Double(estimate) * 60)
            if start >= now || end > now {
                blockingIssues[result.taskId] = result.issue ?? .noSlotInWindow
            }
        }
        return AutoPlanProposal(assignments: assignments, blockingIssues: blockingIssues,
                                baseRevision: revision, anchor: anchor)
    }

    @discardableResult
    func apply(_ proposal: AutoPlanProposal, now: Date = .now) async -> Bool {
        guard proposal.blockingIssues.isEmpty,
              proposal.anchor == AutoPlanEngine.roundUpToFiveMinutes(now) else { return false }
        return await commit(proposal, restoring: false, now: now)
    }

    @discardableResult
    func undo(_ proposal: AutoPlanProposal, now: Date = .now) async -> Bool {
        guard lastAppliedProposal?.decisionID == proposal.decisionID else { return false }
        return await commit(proposal, restoring: true, now: now)
    }

    private func snapshot(now: Date) -> (AutoPlanRevision, [UUID: RhythmTask])? {
        let calendar = config.calendar
        let anchor = AutoPlanEngine.roundUpToFiveMinutes(now)
        guard let context = modelContext,
              let daysEnd = calendar.date(byAdding: .day, value: max(1, config.horizonDays),
                                          to: calendar.startOfDay(for: anchor)),
              let tasks = try? context.fetch(FetchDescriptor<RhythmTask>()) else { return nil }
        let horizonEnd = min(daysEnd, config.horizonEnd ?? daysEnd)

        var obstacles: [AutoPlanObstacle] = []
        var candidates: [AutoPlanCandidate] = []
        var byID: [UUID: RhythmTask] = [:]
        for task in tasks where task.status != .done {
            let estimate = task.estimatedMinutes ?? config.defaultEstimatedMinutes
            if task.status == .inProgress {
                if let active = task.activeFocusBlock(now: now) {
                    obstacles.append(AutoPlanObstacle(start: active.start, end: active.end))
                }
                if let start = task.windowStart {
                    let end = task.windowEnd ?? start.addingTimeInterval(Double(estimate) * 60)
                    obstacles.append(AutoPlanObstacle(start: start, end: end))
                }
                continue
            }
            if task.buddyInbox { continue }
            let fixed = task.scheduleSource == .manual || task.buddyConfirmed || task.buddyCalendarEntry || task.buddyAllDay
            let windows = task.allowedWindows
            let deferred = !windows.isEmpty && windows.allSatisfy { $0.start >= horizonEnd }
            if let start = task.windowStart {
                let end = task.windowEnd ?? start.addingTimeInterval(Double(estimate) * 60)
                // A search bounded to this week cannot safely relocate a later
                // booking. Keep a booking crossing the boundary busy up to it.
                if start >= horizonEnd { continue }
                if fixed || deferred || end > horizonEnd {
                    obstacles.append(AutoPlanObstacle(start: start, end: end))
                    continue
                }
            } else if fixed || deferred {
                continue
            }

            // Only automatically movable tasks reach this point. Never replace a
            // user-entered duration with a learned value.
            let learned = task.durationIsExplicit ? nil : historyEstimate(task)
            let minutes = learned.flatMap { (1...1440).contains($0) ? $0 : nil } ?? task.estimatedMinutes
            candidates.append(AutoPlanCandidate(
                id: task.id, rank: task.prioritizationRank, prioritySortOrder: task.priority.sortOrder,
                createdAt: task.createdAt, estimatedMinutes: minutes, bufferMinutes: task.bufferMinutes,
                deadline: task.deadline, allowedWindows: windows, deadlineIsHard: task.deadlineIsHard,
                previousStart: task.windowStart, previousEnd: task.windowEnd
            ))
            byID[task.id] = task
        }

        if let calendarService {
            let events = calendarService.events(from: anchor, to: horizonEnd, checkingExportsOf: tasks)
            let taskEventIds = CalendarService.unchangedExportIDs(for: tasks, in: events)
            for event in events where !taskEventIds.contains(event.id) {
                obstacles.append(AutoPlanObstacle(start: event.startDate, end: event.endDate))
            }
        }

        // Keep completed activities available as anchors, but never as candidates.
        let gaps = preferredGaps(tasks, now).sorted {
            if $0.start != $1.start { return $0.start < $1.start }
            return $0.preferenceID.uuidString < $1.preferenceID.uuidString
        }
        candidates.sort { $0.id.uuidString < $1.id.uuidString }
        obstacles = obstacles.filter { $0.end > anchor && $0.start < horizonEnd }.sorted {
            $0.start == $1.start ? $0.end < $1.end : $0.start < $1.start
        }
        var settings = config
        settings.transitionMinutes = AutoPlanConfig.buddyTransitionMinutes
        return (AutoPlanRevision(config: settings, candidates: candidates, obstacles: obstacles, gaps: gaps), byID)
    }

    private func commit(_ proposal: AutoPlanProposal, restoring: Bool, now: Date) async -> Bool {
        guard enabled, !isApplying, let context = modelContext,
              let (current, byID) = snapshot(now: now),
              current == (restoring ? proposal.appliedRevision : proposal.baseRevision) else { return false }

        isApplying = true
        defer { isApplying = false }

        let oldSlots = Dictionary(uniqueKeysWithValues: proposal.previousSlots.map { ($0.id, $0) })
        var changes: [(RhythmTask, AutoPlanAssignment, Date?, Date?)] = []
        for result in proposal.assignments {
            guard let task = byID[result.taskId], let old = oldSlots[result.taskId] else { continue }
            let start = restoring ? old.previousStart : result.windowStart
            let end = restoring ? old.previousEnd : result.windowEnd
            guard task.windowStart != start || task.windowEnd != end else { continue }
            changes.append((task, result, task.windowStart, task.windowEnd))
            let change = TaskScheduleChange(
                changeType: restoring ? .restored : .rescheduled,
                previousWindowStart: task.windowStart, previousWindowEnd: task.windowEnd,
                newWindowStart: start, newWindowEnd: end,
                reason: restoring ? "auto_plan_undo" : "auto_plan", wasUserInitiated: restoring
            )
            context.insert(change)
            change.task = task
            task.windowStart = start
            task.windowEnd = end
            task.scheduleSource = start == nil ? .none : .auto
            task.markDirty()
        }

        guard !changes.isEmpty else { return true }
        do { try context.save() }
        catch {
            context.rollback()
            return false
        }

        lastAppliedProposal = restoring ? nil : proposal
        let formatter = ISO8601DateFormatter()
        for (task, result, start, end) in changes {
            didApply(task, result, start, end, restoring)
            eventLogService.log(.windowChanged, taskId: task.id, metadata: [
                "source": restoring ? "auto_plan_undo" : "auto_plan",
                "new_start": task.windowStart.map { formatter.string(from: $0) } ?? "cleared"
            ])
            updateCalendar(task, in: context)
        }
        NotificationCenter.default.post(name: .rhythmPlanDidChange, object: nil)
        for (task, _, _, _) in changes where task.modelContext != nil {
            await notificationScheduler.rescheduleNotifications(for: task)
        }
        return true
    }

    /// Only update existing exports. An external failure never rolls back the local plan.
    private func updateCalendar(_ task: RhythmTask, in context: ModelContext) {
        guard updateExportedEvents, task.windowStart != nil, task.appleCalendarEventIdentifier != nil,
              let calendarService else { return }
        do {
            try calendarService.upsertCalendarEvent(for: task)
            try context.save()
            pendingCalendarUpdates.remove(task.id)
        } catch {
            pendingCalendarUpdates.insert(task.id)
        }
    }

    func retryCalendarUpdates() {
        guard let context = modelContext, !pendingCalendarUpdates.isEmpty,
              let tasks = try? context.fetch(FetchDescriptor<RhythmTask>()) else { return }
        for task in tasks where pendingCalendarUpdates.contains(task.id) && task.status != .done {
            updateCalendar(task, in: context)
        }
    }
}
