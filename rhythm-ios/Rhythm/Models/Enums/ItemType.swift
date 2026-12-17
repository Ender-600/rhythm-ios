import Foundation

/// What this commitment represents, independent of the way its time was chosen.
enum ItemType: String, Codable, CaseIterable {
    case task, event

    var label: String { self == .task ? "任务" : "活动" }
}

enum MovePolicy: String, Codable, CaseIterable {
    case fixed, proposeOnly, automatic

    var label: String {
        switch self {
        case .fixed: "固定时间"
        case .proposeOnly: "改期前确认"
        case .automatic: "允许自动调整"
        }
    }

    /// Attending an event may depend on other people. Only an explicit edit
    /// or a confirmed proposal may move it, even if a client sends "automatic".
    func allowed(for type: ItemType) -> MovePolicy {
        type == .event && self == .automatic ? .fixed : self
    }
}

enum EventOutcome: String, Codable {
    case scheduled, attended, cancelled
}
