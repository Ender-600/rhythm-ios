import Foundation
import SwiftData

/// Private by design. SyncService exports tasks and event logs, never these records.
@Model final class BuddyNote {
    var id: UUID
    var text: String
    var date: Date
    var relatedID: UUID?
    var relatedTitle: String?

    init(_ text: String, task: RhythmTask? = nil, date: Date = .now) {
        self.id = UUID()
        self.text = text
        self.date = date
        self.relatedID = task?.id
        self.relatedTitle = task?.title
    }
}

