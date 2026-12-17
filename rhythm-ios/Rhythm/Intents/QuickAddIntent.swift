//
//  QuickAddIntent.swift
//  Rhythm
//
//  App Intent for Action Button integration
//  Opens Quick Add and starts voice capture
//

import AppIntents
import Foundation

/// App Intent that opens Quick Add and starts voice capture
/// Can be triggered via Shortcuts or Action Button
struct QuickAddIntent: AppIntent {
    static var title: LocalizedStringResource = "Quick Add Task"
    static var description = IntentDescription("Add a task using voice input")
    
    static let supportedModes: IntentModes = .foreground(.immediate)
    
    @MainActor
    func perform() async throws -> some IntentResult {
        CaptureShortcutRouter.shared.submit(.voice)
        return .result()
    }
}

/// Shortcut for adding a task with a specific title
struct AddTaskWithTitleIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Task"
    static var description = IntentDescription("Add a task with a specific title")
    
    @Parameter(title: "Task Title")
    var taskTitle: String
    
    static let supportedModes: IntentModes = .foreground(.immediate)
    
    @MainActor
    func perform() async throws -> some IntentResult {
        CaptureShortcutRouter.shared.submit(.title(taskTitle))
        return .result()
    }
}

// MARK: - App Shortcuts Provider

struct RhythmShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QuickAddIntent(),
            phrases: [
                "Add task with \(.applicationName)",
                "Quick add in \(.applicationName)",
                "New task in \(.applicationName)",
                "Add to \(.applicationName)"
            ],
            shortTitle: "Quick Add",
            systemImageName: "mic.fill"
        )
        
        AppShortcut(
            intent: AddTaskWithTitleIntent(),
            phrases: [
                "Add task to \(.applicationName)",
                "Create task in \(.applicationName)"
            ],
            shortTitle: "Add Task",
            systemImageName: "plus"
        )
    }
}

