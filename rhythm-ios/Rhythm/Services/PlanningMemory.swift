import Foundation
import Observation

/// A private, device-only preference. A note never creates or modifies this record.
struct PlanningPreference: Codable, Equatable {
    enum Scope: String, Codable { case afterInterview }
    enum Source: String, Codable { case settings, restPreview }

    let id: UUID
    let scope: Scope
    var minutes: Int
    var enabled: Bool
    var source: Source
    var confirmedAt: Date
    var expiresAt: Date?
    var lastUsedAt: Date?

    func applies(at date: Date) -> Bool {
        enabled && confirmedAt <= date && (expiresAt.map { date < $0 } ?? true)
    }
}

struct RestRequest {
    let activityID: UUID
    let targetID: UUID
    let minutes: Int
    let expiresAt: Date
    let interactionID: UUID?
    var confirmedEnd: Date? = nil
}

@MainActor @Observable
final class PlanningMemory {
    private struct State: Codable {
        var preference: PlanningPreference?
        var revision = UUID()
        var resetAt = Date.distantPast
    }

    private static let key = "buddy.planning-memory.v1"
    private let defaults: UserDefaults
    private var state: State
    // Session state is deliberately never encoded.
    var rest: RestRequest?

    init(defaults: UserDefaults) {
        self.defaults = defaults
        state = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(State.self, from: $0) } ?? State()
    }

    var revision: UUID { state.revision }
    var preference: PlanningPreference? { state.preference }
    var resetAt: Date { state.resetAt }

    func active(at now: Date) -> PlanningPreference? {
        guard let rule = preference, rule.applies(at: now) else { return nil }
        return rule
    }

    func confirm(minutes: Int, source: PlanningPreference.Source, now: Date = .now, expiresAt: Date? = nil) {
        guard [15, 30, 45].contains(minutes), expiresAt.map({ $0 > now }) ?? true else { return }
        state.preference = PlanningPreference(id: preference?.id ?? UUID(), scope: .afterInterview,
            minutes: minutes, enabled: true, source: source, confirmedAt: now, expiresAt: expiresAt)
        persist()
    }

    func setEnabled(_ enabled: Bool) {
        guard state.preference != nil else { return }
        state.preference?.enabled = enabled
        persist()
    }

    func recordUse(_ ids: [UUID], at date: Date) {
        guard let rule = active(at: date), ids.contains(rule.id) else { return }
        state.preference?.lastUsedAt = date
        persist(invalidate: false)
    }

    func remove() {
        state.preference = nil
        rest = nil
        persist()
    }

    func clear(at date: Date) {
        state.resetAt = date
        remove()
    }

    private func persist(invalidate: Bool = true) {
        if invalidate { state.revision = UUID() }
        if let data = try? JSONEncoder().encode(state) { defaults.set(data, forKey: Self.key) }
    }
}
