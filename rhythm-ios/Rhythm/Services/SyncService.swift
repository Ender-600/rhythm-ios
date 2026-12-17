// Rhythm/Services/SyncService.swift
import Foundation
import SwiftData
import Network
import Supabase

@Observable
@MainActor
final class SyncService {
    private static let cloudSyncEnabledKey = "cloudSyncEnabled"

    // MARK: - Published State
    private(set) var isSyncing = false
    private(set) var lastSyncTime: Date?
    private(set) var pendingTaskCount = 0
    private(set) var pendingEventCount = 0
    private(set) var legacyItemSchema = false
    private(set) var isOnline = true
    private(set) var lastError: SyncError?
    private(set) var isCloudSyncEnabled: Bool
    
    // MARK: - Private Properties
    private var modelContext: ModelContext?
    private let client = SupabaseConfig.client
    private let pathMonitor: NWPathMonitor
    private let monitorQueue = DispatchQueue(label: "com.rhythm.syncmonitor")
    @ObservationIgnored private nonisolated(unsafe) var syncTimer: Timer?
    private let authService: AuthService
    
    // MARK: - Types
    enum SyncError: LocalizedError {
        case cloudSyncDisabled
        case notAuthenticated
        case offline
        case databaseError(String)
        case networkError(String)
        
        var errorDescription: String? {
            switch self {
            case .cloudSyncDisabled: return "cloud sync is off"
            case .notAuthenticated: return "please sign in first"
            case .offline: return "offline. changes are saved locally"
            case .databaseError(let msg): return "database error: \(msg)"
            case .networkError(let msg): return "network error: \(msg)"
            }
        }
    }
    
    // MARK: - Initialization
    init(authService: AuthService) {
        self.authService = authService
        self.isCloudSyncEnabled = UserDefaults.standard.bool(forKey: Self.cloudSyncEnabledKey)
        self.pathMonitor = NWPathMonitor()
        startNetworkMonitoring()
    }
    
    deinit {
        pathMonitor.cancel()
        syncTimer?.invalidate()
    }
    
    // MARK: - Configuration
    func configure(with modelContext: ModelContext) {
        self.modelContext = modelContext
        Task {
            await refreshPendingCounts()
        }
        if isCloudSyncEnabled {
            startPeriodicSync()
        }
    }

    func setCloudSyncEnabled(_ enabled: Bool) {
        isCloudSyncEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.cloudSyncEnabledKey)

        if enabled {
            startPeriodicSync()
            Task {
                await syncAll()
            }
        } else {
            syncTimer?.invalidate()
            syncTimer = nil
            lastError = nil
        }
    }
    
    // MARK: - Network Monitoring
    private func startNetworkMonitoring() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                let wasOffline = self?.isOnline == false
                self?.isOnline = path.status == .satisfied
                
                if wasOffline && path.status == .satisfied && self?.isCloudSyncEnabled == true {
                    await self?.syncAll()
                }
            }
        }
        pathMonitor.start(queue: monitorQueue)
    }
    
    // MARK: - Periodic Sync
    private func startPeriodicSync() {
        syncTimer?.invalidate()
        guard isCloudSyncEnabled else { return }
        syncTimer = Timer.scheduledTimer(
            withTimeInterval: AppConfig.syncInterval,
            repeats: true
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.syncAll()
            }
        }
    }
    
    // MARK: - Sync Methods
    func syncAll() async {
        guard !isSyncing else { return }
        guard isCloudSyncEnabled else {
            lastError = .cloudSyncDisabled
            return
        }
        guard isOnline else {
            lastError = .offline
            return
        }
        guard authService.isAuthenticated else {
            lastError = .notAuthenticated
            return
        }
        guard let context = modelContext else { return }
        
        isSyncing = true
        lastError = nil
        
        do {
            try await syncTasks(context: context)
            try await syncEvents(context: context)
            lastSyncTime = Date()
        } catch let error as SyncError {
            lastError = error
        } catch {
            lastError = .networkError(error.localizedDescription)
        }
        
        await refreshPendingCounts()
        isSyncing = false
    }
    
    // MARK: - Schedule item sync (separate from event_logs)
    // Only a missing-column response allows a legacy payload. Auth/network
    // failures must not downgrade the schema or cause duplicate inserts.
    private func supportsItemMetadata() async throws -> Bool {
        do {
            _ = try await client.from("tasks").select("item_type,move_policy").limit(0).execute()
            return true
        } catch let error as PostgrestError where Self.missingItemColumns(code: error.code, message: error.message) {
            return false
        }
    }

    static func missingItemColumns(code: String?, message: String) -> Bool {
        (code == "42703" || code == "PGRST204") && (message.contains("item_type") || message.contains("move_policy"))
    }

    struct ItemMetadata: Encodable {
        let item_type: ItemType?
        let move_policy: MovePolicy?

        init?(_ item: RhythmTask, supported: Bool) {
            guard supported || item.itemType == .task else { return nil }
            item_type = supported ? item.itemType : nil
            move_policy = supported ? item.movePolicy : nil
        }
    }

    private func syncTasks(context: ModelContext) async throws {
        guard let userId = authService.userId else {
            throw SyncError.notAuthenticated
        }
        
        // get tasks to sync
        var descriptor = FetchDescriptor<RhythmTask>(predicate: #Predicate { $0.dirtyFlag == true })
        descriptor.fetchLimit = 50
        guard try context.fetchCount(descriptor) > 0 else { return }
        let supported = try await supportsItemMetadata()
        legacyItemSchema = !supported
        if !supported {
            // Do not let a backlog of local events starve valid legacy tasks.
            descriptor.predicate = #Predicate { $0.dirtyFlag == true && !$0.buddyCalendarEntry }
        }
        let dirtyTasks = try context.fetch(descriptor)
        var failed = false
        for task in dirtyTasks {
            guard let metadata = ItemMetadata(task, supported: supported) else { continue }
            do {
                if task.serverId == nil {
                    // create new task
                    try await createTask(task, userId: userId, metadata: metadata)
                } else {
                    // update task
                    try await updateTask(task, metadata: metadata)
                }
                
                task.dirtyFlag = false
                task.lastSyncedAt = Date()
            } catch {
                failed = true
                // continue syncing other tasks
            }
        }
        
        try context.save()
        if failed { throw SyncError.databaseError("部分事项未上传，将在下次同步时重试。") }
    }
    
    private func createTask(_ task: RhythmTask, userId: UUID, metadata: ItemMetadata) async throws {
        struct TaskRow: Codable {
            let item_type: ItemType?
            let move_policy: MovePolicy?
            let user_id: UUID
            let local_id: UUID
            let title: String
            let utterance_text: String?
            let window_start: Date?
            let window_end: Date?
            let buffer_minutes: Int
            let status: String
            let priority: String
            let snooze_count: Int
            let opening_action: String?
            let total_active_seconds: Double
        }
        
        let row = TaskRow(
            item_type: metadata.item_type, move_policy: metadata.move_policy,
            user_id: userId,
            local_id: task.id,
            title: task.title,
            utterance_text: task.utteranceText,
            window_start: task.windowStart,
            window_end: task.windowEnd,
            buffer_minutes: task.bufferMinutes,
            status: task.statusRaw,
            priority: task.priorityRaw,
            snooze_count: task.snoozeCount,
            opening_action: task.openingAction,
            total_active_seconds: task.totalActiveSeconds
        )
        
        let response: [TaskResponse] = try await client
            .from("tasks")
            .insert(row)
            .select()
            .execute()
            .value
        
        if let serverId = response.first?.id {
            task.serverId = serverId.uuidString
        }
    }
    
    private func updateTask(_ task: RhythmTask, metadata: ItemMetadata) async throws {
        guard let serverId = task.serverId else { return }
        
        struct TaskUpdate: Codable {
            let item_type: ItemType?
            let move_policy: MovePolicy?
            let title: String
            let window_start: Date?
            let window_end: Date?
            let status: String
            let priority: String
            let snooze_count: Int
            let total_active_seconds: Double
            let completed_at: Date?
            let updated_at: Date
        }
        
        let update = TaskUpdate(
            item_type: metadata.item_type, move_policy: metadata.move_policy,
            title: task.title,
            window_start: task.windowStart,
            window_end: task.windowEnd,
            status: task.statusRaw,
            priority: task.priorityRaw,
            snooze_count: task.snoozeCount,
            total_active_seconds: task.totalActiveSeconds,
            completed_at: task.completedAt,
            updated_at: Date()
        )
        
        try await client
            .from("tasks")
            .update(update)
            .eq("id", value: serverId)
            .execute()
    }
    
    // MARK: - Event Sync
    private func syncEvents(context: ModelContext) async throws {
        guard let userId = authService.userId else {
            throw SyncError.notAuthenticated
        }
        
        let predicate = #Predicate<EventLog> { $0.dirtyFlag == true }
        var descriptor = FetchDescriptor<EventLog>(predicate: predicate)
        descriptor.fetchLimit = 100
        
        let dirtyEvents = try context.fetch(descriptor)
        guard !dirtyEvents.isEmpty else { return }
        
        // batch upload events
        struct EventRow: Codable {
            let user_id: UUID
            let local_id: UUID
            let event_type: String
            let occurred_at: Date
            let task_id: UUID?
            let metadata: String?
            let timezone: String
        }
        
        let eventRows = dirtyEvents.map { event in
            EventRow(
                user_id: userId,
                local_id: event.id,
                event_type: event.eventType,
                occurred_at: event.occurredAt,
                task_id: event.taskId,
                metadata: event.metadata,
                timezone: event.timezone
            )
        }
        
        try await client
            .from("event_logs")
            .insert(eventRows)
            .execute()
        
        // mark as synced
        for event in dirtyEvents {
            event.markUploaded()
        }
        
        try context.save()
    }
    
    // MARK: - Pending Counts
    func refreshPendingCounts() async {
        guard let context = modelContext else {
            pendingTaskCount = 0
            pendingEventCount = 0
            return
        }
        
        let taskPredicate = #Predicate<RhythmTask> { $0.dirtyFlag == true }
        var taskDescriptor = FetchDescriptor<RhythmTask>(predicate: taskPredicate)
        taskDescriptor.propertiesToFetch = []
        
        let eventPredicate = #Predicate<EventLog> { $0.dirtyFlag == true }
        var eventDescriptor = FetchDescriptor<EventLog>(predicate: eventPredicate)
        eventDescriptor.propertiesToFetch = []
        
        do {
            pendingTaskCount = try context.fetchCount(taskDescriptor)
            pendingEventCount = try context.fetchCount(eventDescriptor)
        } catch {
            pendingTaskCount = 0
            pendingEventCount = 0
        }
    }
}

// MARK: - Response Types
private struct TaskResponse: Codable {
    let id: UUID
}
