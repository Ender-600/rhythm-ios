import Foundation

/// Only a confirmed activity kind and a time interval cross into the planner.
extension ContextBuilder {
    static func recoveryGaps(tasks: [RhythmTask], memory: PlanningMemory, now: Date) -> [AutoPlanGap] {
        guard let rule = memory.active(at: now) else { return [] }
        return tasks.compactMap { task in
            guard task.isInterview, !task.buddyAllDay, task.skippedAt == nil, !task.buddyInbox,
                  let anchor = task.status == .done ? task.completedAt : task.windowEnd,
                  anchor >= memory.resetAt,
                  rule.expiresAt.map({ anchor < $0 }) ?? true else { return nil }
            let gap = AutoPlanGap(preferenceID: rule.id, start: anchor, minutes: rule.minutes)
            return gap.end > now ? gap : nil
        }
    }
}
