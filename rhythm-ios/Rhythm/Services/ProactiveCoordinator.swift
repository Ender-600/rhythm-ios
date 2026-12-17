import Foundation

/// Main-actor read/modify/write keeps the reservation and daily quota shared
/// between home views without putting a task title or a note in UserDefaults.
@MainActor
struct ProactiveCoordinator {
    private struct Ledger: Codable, Equatable {
        var clearedAt = Date.distantPast
        var entries: [ProactiveInteraction] = []
    }

    let defaults: UserDefaults
    private let key = "buddy.proactive.v1"
    private var ledger: Ledger {
        guard let data = defaults.data(forKey: key) else { return Ledger() }
        return (try? JSONDecoder().decode(Ledger.self, from: data)) ?? Ledger()
    }

    private func save(_ state: Ledger) {
        if let data = try? JSONEncoder().encode(state) { defaults.set(data, forKey: key) }
    }

    func reset(at now: Date) {
        save(Ledger(clearedAt: now))
    }

    var clearedAt: Date { ledger.clearedAt }

    func reserve(_ triggers: [ProactiveTrigger], context: ProactiveContext,
                 visibleID: UUID? = nil) -> ProactiveInteraction? {
        let original = ledger
        var state = original
        defer { if state != original { save(state) } }
        let now = context.now
        // Keep the last two explicit responses per topic for the cooldown.
        // Retain other records through the day when their invitation expires.
        let recent = ProactiveTrigger.Topic.allCases.flatMap { topic in
            state.entries.filter { entry in
                entry.trigger.topic == topic && (entry.response == .declined || entry.response == .engaged)
            }.sorted { ($0.respondedAt ?? .distantPast) > ($1.respondedAt ?? .distantPast) }.prefix(2).map(\.id)
        }
        let today = context.calendar.startOfDay(for: now)
        state.entries.removeAll { $0.trigger.expiresAt < today && !recent.contains($0.id) }

        // Drop pending retries for deleted/rescheduled tasks, completed reviews,
        // and explicit opt-outs. Do not count cancelled invitations as declines.
        let paused = !context.enabled || context.quietDate.map { context.calendar.isDate($0, inSameDayAs: now) } == true
        for index in state.entries.indices {
            let entry = state.entries[index]
            if paused || !triggers.contains(entry.trigger) || entry.trigger.expiresAt <= now {
                state.entries[index].retryAt = nil
                state.entries[index].reservedAt = nil
            }
        }
        guard !paused else { return nil }

        for trigger in triggers.sorted(by: ProactivePolicy.precedes) where trigger.occurrence > state.clearedAt {
            let existing = state.entries.firstIndex { $0.trigger == trigger }
            let decision = ProactivePolicy.evaluate(trigger, context: context, history: state.entries, visibleID: visibleID)
            guard decision != .silence else { continue }
            let index = existing ?? state.entries.count
            if existing == nil {
                state.entries.append(ProactiveInteraction(id: UUID(), trigger: trigger, eligibleAt: trigger.eligibleAt))
            }
            if case .deferUntil(let date) = decision {
                state.entries[index].eligibleAt = date
                continue
            }
            if visibleID != state.entries[index].id {
                state.entries[index].reservedAt = now
            }
            return state.entries[index]
        }
        return nil
    }

    /// Called only by the visible home bubble, never by background evaluation.
    @discardableResult
    func shown(_ invitation: ProactiveInteraction, at now: Date) -> Bool {
        var state = ledger
        guard let index = state.entries.firstIndex(where: { $0.id == invitation.id }),
              let claim = invitation.reservedAt, state.entries[index].reservedAt == claim,
              now < invitation.trigger.expiresAt else { return false }
        state.entries[index].reservedAt = nil
        if invitation.retryAt != nil {
            state.entries[index].retryAt = nil
            state.entries[index].retryShownAt = now
            state.entries[index].response = nil
        } else {
            state.entries[index].shownAt = now
        }
        save(state)
        return true
    }

    @discardableResult
    func respond(_ id: UUID, _ response: ProactiveInteraction.Response,
                 at now: Date, retryAt: Date? = nil) -> Bool {
        var state = ledger
        guard let index = state.entries.firstIndex(where: { $0.id == id }) else { return false }
        let entry = state.entries[index]
        guard entry.shownAt != nil, entry.response == nil else { return false }
        if response == .later {
            guard entry.retryShownAt == nil, let retryAt, retryAt > now,
                  retryAt < entry.trigger.expiresAt else { return false }
            state.entries[index].retryAt = retryAt
            state.entries[index].eligibleAt = retryAt
        }
        state.entries[index].response = response
        state.entries[index].respondedAt = now
        save(state)
        return true
    }

    func currentReview(taskID: UUID, now: Date = .now) -> ProactiveInteraction? {
        ledger.entries.last {
            $0.trigger.taskID == taskID && $0.trigger.topic == .reflection &&
            $0.shownAt != nil && now < $0.trigger.expiresAt
        }
    }

    func recentInteractionID(taskID: UUID, now: Date = .now) -> UUID? {
        ledger.entries.filter {
            $0.trigger.taskID == taskID && $0.shownAt != nil && $0.response == .engaged && now < $0.trigger.expiresAt
        }.max { ($0.respondedAt ?? .distantPast) < ($1.respondedAt ?? .distantPast) }?.id
    }
}
