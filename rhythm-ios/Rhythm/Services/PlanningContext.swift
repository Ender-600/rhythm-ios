import Foundation

/// Only a confirmed activity kind and a time interval cross into the planner.
extension ContextBuilder {
    static func recoveryGaps(tasks: [RhythmTask], memory: PlanningMemory, now: Date) -> [AutoPlanGap] {
        guard let rule = memory.active(at: now) else { return [] }
        return tasks.compactMap { task in
            guard task.isInterview, !task.buddyAllDay, !task.buddyInbox,
                  let anchor = task.isActiveItem ? task.windowEnd : task.confirmedActivityEnd,
                  anchor >= memory.resetAt,
                  rule.expiresAt.map({ anchor < $0 }) ?? true else { return nil }
            let gap = AutoPlanGap(preferenceID: rule.id, start: anchor, minutes: rule.minutes)
            return gap.end > now ? gap : nil
        }
    }
}
