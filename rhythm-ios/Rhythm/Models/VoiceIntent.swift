//
//  VoiceIntent.swift
//  Rhythm
//
//  Voice intent models for LLM-parsed user commands
//  Supports multiple intents in a single utterance (create + update)
//

import Foundation

// MARK: - Voice Intent Result (Top Level)

/// Which parser produced the draft. Older servers may omit this information.
enum IntentParseSource: String, Codable {
    case llm
    case backendFallback = "backend_fallback"
    case device = "ios_fallback"
}

/// Represents all parsed intents from user's voice input
/// A single utterance can contain multiple intents
struct VoiceIntentResult: Codable {
    /// Tasks and events to create. The wire keys are kept for compatibility.
    let createIntents: [CreateTaskIntent]
    
    /// Tasks to update
    let updateIntents: [UpdateTaskIntent]
    
    /// Raw utterance for reference
    let rawUtterance: String
    
    /// Overall confidence score
    let confidence: Double
    var source: IntentParseSource? = nil
    
    /// Whether any intents were parsed
    var hasIntents: Bool {
        !createIntents.isEmpty || !updateIntents.isEmpty
    }
    
    /// Total number of intents
    var totalIntentCount: Int {
        createIntents.count + updateIntents.count
    }
    
    /// Whether this has only create intents
    var isCreateOnly: Bool {
        !createIntents.isEmpty && updateIntents.isEmpty
    }
    
    /// Whether this has only update intents
    var isUpdateOnly: Bool {
        createIntents.isEmpty && !updateIntents.isEmpty
    }
    
    /// Whether this has mixed intents
    var isMixed: Bool {
        !createIntents.isEmpty && !updateIntents.isEmpty
    }
    
    /// Empty result
    static func empty(utterance: String) -> VoiceIntentResult {
        VoiceIntentResult(
            createIntents: [],
            updateIntents: [],
            rawUtterance: utterance,
            confidence: 0
        )
    }
}

// MARK: - Legacy Single Intent (for backward compatibility)

/// Single intent enum for simpler cases
enum VoiceIntent: Codable {
    case createTask(CreateTaskIntent)
    case updateTask(UpdateTaskIntent)
    case unknown(String)
    
    var isCreateTask: Bool {
        if case .createTask = self { return true }
        return false
    }
    
    var isUpdateTask: Bool {
        if case .updateTask = self { return true }
        return false
    }
}

// MARK: - Create Task Intent

/// One proposed task or event. Parser output never grants automatic movement.
struct CreateTaskIntent: Codable {
    /// Task title (required)
    let title: String
    
    /// Suggested schedule window
    let scheduleWindow: ScheduleWindow?
    
    /// Deadline if mentioned
    let deadline: Date?
    
    /// Priority level (defaults to normal)
    let priority: TaskPriority
    
    /// Optional note/description
    let note: String?
    
    /// Raw utterance for reference
    let rawUtterance: String
    
    /// Confidence score (0-1)
    let confidence: Double

    /// An estimated duration can be given even when no start time was requested.
    var durationMinutes: Int? = nil
    var deadlineIsHard = false
    var explicitDuration: Bool? = nil
    let itemType: ItemType
    let movePolicy: MovePolicy
    let needsConfirmation: Bool
    let isInterview: Bool

    init(title: String, scheduleWindow: ScheduleWindow?, deadline: Date?, priority: TaskPriority,
         note: String?, rawUtterance: String, confidence: Double, durationMinutes: Int? = nil,
         deadlineIsHard: Bool = false, explicitDuration: Bool? = nil, itemType: ItemType? = nil,
         movePolicy: MovePolicy? = nil, needsConfirmation: Bool? = nil, isInterview: Bool? = nil) {
        let label = ItemRecognition.splitLabel(title)
        self.title = label.title
        self.scheduleWindow = scheduleWindow
        self.deadline = deadline
        self.priority = priority
        self.note = note
        self.rawUtterance = rawUtterance
        self.confidence = confidence
        self.durationMinutes = durationMinutes
        self.deadlineIsHard = deadlineIsHard
        self.explicitDuration = explicitDuration

        let detected = itemType ?? label.type ?? ItemRecognition.type(of: title)
        let kind = detected ?? .task
        self.itemType = kind
        let fallback = ItemRecognition.policy(for: kind, title: title, window: scheduleWindow)
        self.movePolicy = movePolicy == .automatic ? fallback : (movePolicy ?? fallback)
        let eventNeedsTime = kind == .event && (scheduleWindow?.start == nil || scheduleWindow?.isFlexible == true)
        self.needsConfirmation = detected == nil || needsConfirmation == true || eventNeedsTime ||
            movePolicy == .automatic || (kind == .task && isInterview == true)
        self.isInterview = kind == .event && (isInterview ?? ItemRecognition.isInterview(title))
    }
    
    /// Whether the intent has minimum required info
    var isValid: Bool {
        !needsConfirmation && !title.isEmpty && (itemType == .event ? scheduleWindow?.start != nil : scheduleWindow != nil || deadline != nil)
    }
    
    /// Whether only title was extracted (minimal info)
    var isMinimal: Bool {
        scheduleWindow == nil && deadline == nil
    }
}

/// Schedule window parsed from user's voice
struct ScheduleWindow: Codable {
    let start: Date?
    let end: Date?
    let label: String // "this evening", "tomorrow morning", etc.
    let isFlexible: Bool // "around 3pm" vs "at 3pm"
    var allowedWindows: [DateInterval]? = nil
    
    /// Description for display
    var displayDescription: String {
        if let start = start {
            let formatter = DateFormatter()
            formatter.dateFormat = "EEE, MMM d 'at' h:mm a"
            return formatter.string(from: start)
        }
        return label
    }
}

// MARK: - Update Task Intent

/// Intent to update an existing task
struct UpdateTaskIntent: Codable {
    /// The action to perform
    let action: TaskAction
    
    /// How to identify the target task(s)
    let targetQuery: TaskTargetQuery
    
    /// Additional parameters for certain actions
    let parameters: ActionParameters?
    
    /// Raw utterance for reference
    let rawUtterance: String
    
    /// Confidence score (0-1)
    let confidence: Double
}

/// Actions that can be performed on tasks
enum TaskAction: String, Codable, CaseIterable {
    case start = "task_started"
    case pause = "task_paused"
    case resume = "task_resumed"
    case complete = "task_completed"
    case skip = "task_skipped"
    case delete = "task_deleted"
    case snooze = "task_snoozed"
    case reschedule = "task_rescheduled"
    
    var displayName: String {
        switch self {
        case .start: return "Start"
        case .pause: return "Pause"
        case .resume: return "Resume"
        case .complete: return "Complete"
        case .skip: return "Skip"
        case .delete: return "Delete"
        case .snooze: return "Snooze"
        case .reschedule: return "Reschedule"
        }
    }
    
    var pastTenseDescription: String {
        switch self {
        case .start: return "started"
        case .pause: return "paused"
        case .resume: return "resumed"
        case .complete: return "completed"
        case .skip: return "skipped"
        case .delete: return "deleted"
        case .snooze: return "snoozed"
        case .reschedule: return "rescheduled"
        }
    }
    
    var confirmationMessage: String {
        switch self {
        case .start: return "Let's get started!"
        case .pause: return "Taking a break"
        case .resume: return "Picking up where you left off"
        case .complete: return "Nice work! ✓"
        case .skip: return "Skipped for now"
        case .delete: return "Removed"
        case .snooze: return "Snoozed"
        case .reschedule: return "Rescheduled"
        }
    }
}

/// How to identify the target task(s)
struct TaskTargetQuery: Codable {
    /// Keywords from task title
    let titleKeywords: [String]?
    
    /// Reference like "my first task", "the meeting task"
    let reference: String?
    
    /// Time-based reference like "the task for this afternoon"
    let timeReference: String?
    
    /// Status filter like "all in progress tasks"
    let statusFilter: TaskStatus?
    
    /// Priority filter
    let priorityFilter: TaskPriority?
    
    /// Whether this targets multiple tasks
    let isMultiple: Bool
    
    /// Original text describing the target
    let rawDescription: String
    /// Filter the target without changing the saved item's type or policy.
    var itemType: ItemType? = nil
}

/// Additional parameters for certain actions
struct ActionParameters: Codable {
    /// For snooze: how long to snooze
    let snoozeDuration: TimeInterval?
    
    /// For snooze: specific time to snooze until
    let snoozeUntil: Date?
    
    /// For reschedule: new schedule window
    let newSchedule: ScheduleWindow?
    
    /// For any action: reason/note
    let reason: String?
    var durationMinutes: Int? = nil
    var deadline: Date? = nil
    var deadlineIsHard: Bool? = nil
}

// MARK: - LLM Response Structure

/// The structure we expect back from the LLM (supports multiple intents)
struct LLMIntentResponse: Codable {
    /// List of tasks to create
    let createTasks: [LLMCreateTaskData]?
    
    /// List of tasks to update
    let updateTasks: [LLMUpdateTaskData]?
    
    /// Overall confidence
    let confidence: Double
    var source: String? = nil
    
    enum CodingKeys: String, CodingKey {
        case createTasks = "create_tasks"
        case updateTasks = "update_tasks"
        case confidence
        case source
    }
    
    // Legacy single-intent support
    var intentType: String {
        if let creates = createTasks, !creates.isEmpty, (updateTasks ?? []).isEmpty {
            return "create_task"
        } else if let updates = updateTasks, !updates.isEmpty, (createTasks ?? []).isEmpty {
            return "update_task"
        } else if (createTasks ?? []).isEmpty && (updateTasks ?? []).isEmpty {
            return "unknown"
        } else {
            return "mixed"
        }
    }
}

struct WireWindow: Codable {
    let start: String
    let end: String
}

struct LLMCreateTaskData: Codable {
    let title: String
    var itemType: ItemType?
    var movePolicy: MovePolicy?
    var needsConfirmation: Bool?
    var isInterview: Bool?
    let scheduleDescription: String?
    let scheduleStart: String? // ISO8601 date string
    let scheduleEnd: String?
    let deadline: String? // ISO8601 date string
    let priority: String? // "urgent", "normal", "low"
    let note: String?
    let isFlexible: Bool?
    var timeKind: String?
    var durationMinutes: Int?
    var allowedWindows: [WireWindow]?
    var deadlineIsHard: Bool?
    
    enum CodingKeys: String, CodingKey {
        case title
        case itemType = "item_type"
        case movePolicy = "move_policy"
        case needsConfirmation = "needs_confirmation"
        case isInterview = "is_interview"
        case scheduleDescription = "schedule_description"
        case scheduleStart = "schedule_start"
        case scheduleEnd = "schedule_end"
        case deadline
        case priority
        case note
        case isFlexible = "is_flexible"
        case timeKind = "time_kind"
        case durationMinutes = "duration_minutes"
        case allowedWindows = "allowed_windows"
        case deadlineIsHard = "deadline_is_hard"
    }
}

struct LLMUpdateTaskData: Codable {
    let action: String // TaskAction raw value
    var itemType: ItemType?
    let targetDescription: String
    let titleKeywords: [String]?
    let timeReference: String?
    let statusFilter: String?
    let isMultiple: Bool?
    let snoozeDuration: Int? // minutes
    let snoozeUntil: String? // ISO8601
    let newScheduleDescription: String?
    let newScheduleStart: String?
    let newScheduleEnd: String?
    var timeKind: String?
    var durationMinutes: Int?
    var allowedWindows: [WireWindow]?
    var deadline: String?
    var deadlineIsHard: Bool?
    let reason: String?
    
    enum CodingKeys: String, CodingKey {
        case action
        case itemType = "item_type"
        case targetDescription = "target_description"
        case titleKeywords = "title_keywords"
        case timeReference = "time_reference"
        case statusFilter = "status_filter"
        case isMultiple = "is_multiple"
        case snoozeDuration = "snooze_duration"
        case snoozeUntil = "snooze_until"
        case newScheduleDescription = "new_schedule_description"
        case newScheduleStart = "new_schedule_start"
        case newScheduleEnd = "new_schedule_end"
        case timeKind = "time_kind"
        case durationMinutes = "duration_minutes"
        case allowedWindows = "allowed_windows"
        case deadline
        case deadlineIsHard = "deadline_is_hard"
        case reason
    }
}

// MARK: - Intent Parsing Helpers

extension LLMIntentResponse {
    private func parseISODate(_ value: String?) -> Date? {
        guard let value else { return nil }

        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractionalFormatter.date(from: value) {
            return date
        }

        let standardFormatter = ISO8601DateFormatter()
        standardFormatter.formatOptions = [.withInternetDateTime]
        return standardFormatter.date(from: value)
    }

    private func schedule(kind: String?, windows: [WireWindow]?, start: String?, end: String?,
                          label: String?, flexible: Bool) -> ScheduleWindow? {
        if kind == "unscheduled" { return nil }
        let from = parseISODate(start)
        let until = parseISODate(end)
        if kind == "window" {
            let ranges = (windows ?? []).compactMap { window -> DateInterval? in
                guard let a = parseISODate(window.start), let b = parseISODate(window.end), b > a else { return nil }
                return DateInterval(start: a, end: b)
            }.sorted { $0.start < $1.start }
            guard let first = ranges.first else { return nil }
            return ScheduleWindow(start: first.start, end: nil, label: label ?? "", isFlexible: true, allowedWindows: ranges)
        }
        guard from != nil || until != nil || label != nil else { return nil }
        // Older servers sometimes encode a whole day part as a flexible slot.
        if kind == nil, flexible, let from, let until, until > from {
            return ScheduleWindow(start: from, end: nil, label: label ?? "", isFlexible: true,
                                  allowedWindows: [DateInterval(start: from, end: until)])
        }
        return ScheduleWindow(start: from, end: until, label: label ?? "", isFlexible: kind == "exact" ? false : flexible)
    }

    /// Convert LLM response to VoiceIntentResult (supports multiple intents)
    func toVoiceIntentResult(rawUtterance: String) -> VoiceIntentResult {
        // Parse all create intents
        var createIntents: [CreateTaskIntent] = []
        if let createTasks = createTasks {
            for data in createTasks {
                // Parse schedule window
                let scheduleWindow = schedule(kind: data.timeKind, windows: data.allowedWindows,
                                              start: data.scheduleStart, end: data.scheduleEnd,
                                              label: data.scheduleDescription, flexible: data.isFlexible ?? false)
                
                // Parse deadline
                let deadline = parseISODate(data.deadline)
                
                // Parse priority
                let priority = TaskPriority(rawValue: data.priority ?? "normal") ?? .normal
                
                let intent = CreateTaskIntent(
                    title: data.title,
                    scheduleWindow: scheduleWindow,
                    deadline: deadline,
                    priority: priority,
                    note: data.note,
                    rawUtterance: rawUtterance,
                    confidence: confidence,
                    durationMinutes: data.durationMinutes.flatMap { (1...1440).contains($0) ? $0 : nil },
                    deadlineIsHard: data.deadlineIsHard ?? false,
                    explicitDuration: data.durationMinutes != nil || scheduleWindow?.end != nil,
                    itemType: data.itemType, movePolicy: data.movePolicy,
                    needsConfirmation: data.needsConfirmation, isInterview: data.isInterview
                )
                createIntents.append(intent)
            }
        }
        
        // Parse all update intents
        var updateIntents: [UpdateTaskIntent] = []
        if let updateTasks = updateTasks {
            for data in updateTasks {
                guard let action = TaskAction(rawValue: data.action) else { continue }
                
                // Parse target query
                let statusFilter = data.statusFilter.flatMap { TaskStatus(rawValue: $0) }
                let label = ItemRecognition.splitLabel(data.targetDescription)
                let targetQuery = TaskTargetQuery(
                    titleKeywords: data.titleKeywords,
                    reference: nil,
                    timeReference: data.timeReference,
                    statusFilter: statusFilter,
                    priorityFilter: nil,
                    isMultiple: data.isMultiple ?? false,
                    rawDescription: label.title,
                    itemType: data.itemType ?? label.type ?? ItemRecognition.type(of: label.title)
                )
                
                // Parse action parameters
                var parameters: ActionParameters? = nil
                if action == .snooze || action == .reschedule {
                    let newSchedule = schedule(kind: data.timeKind, windows: data.allowedWindows,
                                               start: data.newScheduleStart, end: data.newScheduleEnd,
                                               label: data.newScheduleDescription, flexible: false)
                    
                    let snoozeUntil = parseISODate(data.snoozeUntil)
                    let snoozeDuration = data.snoozeDuration.map { TimeInterval($0) * 60 }
                    
                    parameters = ActionParameters(
                        snoozeDuration: snoozeDuration,
                        snoozeUntil: snoozeUntil,
                        newSchedule: newSchedule,
                        reason: data.reason,
                        durationMinutes: data.durationMinutes.flatMap { (1...1440).contains($0) ? $0 : nil },
                        deadline: parseISODate(data.deadline), deadlineIsHard: data.deadlineIsHard
                    )
                }
                
                let intent = UpdateTaskIntent(
                    action: action,
                    targetQuery: targetQuery,
                    parameters: parameters,
                    rawUtterance: rawUtterance,
                    confidence: confidence
                )
                updateIntents.append(intent)
            }
        }
        
        return VoiceIntentResult(
            createIntents: createIntents,
            updateIntents: updateIntents,
            rawUtterance: rawUtterance,
            confidence: confidence,
            source: source.flatMap(IntentParseSource.init(rawValue:))
        )
    }
    
    /// Convert to single VoiceIntent (legacy support, uses first intent only)
    func toVoiceIntent(rawUtterance: String) -> VoiceIntent {
        let result = toVoiceIntentResult(rawUtterance: rawUtterance)
        
        if let firstCreate = result.createIntents.first {
            return .createTask(firstCreate)
        } else if let firstUpdate = result.updateIntents.first {
            return .updateTask(firstUpdate)
        } else {
            return .unknown(rawUtterance)
        }
    }
}
