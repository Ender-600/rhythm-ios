//
//  CalendarService.swift
//  Rhythm
//
//  Bridges Rhythm plans with the user's Apple Calendar.
//

import CryptoKit
import EventKit
import Foundation

struct AppleCalendarEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let calendarTitle: String
    var isAllDay = false
    var location: String? = nil
    var exportRevision: CalendarExportRevision?
}

/// EventKit timestamps alone can miss two writes in the same second. Keep a
/// digest of exported fields, never the external notes or URL themselves.
struct CalendarExportRevision: Equatable {
    static let marker = "由 Rhythm 创建"
    let modifiedAt: Date
    let fingerprint: Data

    init?(modifiedAt: Date?, calendarID: String, title: String, start: Date, end: Date,
          allDay: Bool, location: String?, notes: String?, url: String?) {
        guard let modifiedAt, !calendarID.isEmpty, end > start, let notes,
              notes == Self.marker || notes.hasPrefix(Self.marker + "\n") else { return nil }
        let fields = [calendarID, title, String(start.timeIntervalSinceReferenceDate.bitPattern),
                      String(end.timeIntervalSinceReferenceDate.bitPattern), String(allDay), location, notes, url]
        guard let bytes = try? JSONEncoder().encode(fields) else { return nil }
        self.modifiedAt = modifiedAt
        fingerprint = Data(SHA256.hash(data: bytes))
    }

    init?(_ event: EKEvent) {
        guard !event.hasRecurrenceRules, !event.isDetached, event.status != .canceled,
              let calendar = event.calendar, calendar.allowsContentModifications,
              let title = event.title, let start = event.startDate, let end = event.endDate else { return nil }
        self.init(modifiedAt: event.lastModifiedDate, calendarID: calendar.calendarIdentifier, title: title,
                  start: start, end: end, allDay: event.isAllDay, location: event.location, notes: event.notes,
                  url: event.url?.absoluteString)
    }
}

struct CalendarExportResult: Equatable {
    var exported: Int = 0
    var skipped: Int = 0
    var failed: Int = 0
}

@Observable
@MainActor
final class CalendarService {
    static let addRhythmPlansToAppleCalendarKey = "addRhythmPlansToAppleCalendar"

    enum AccessLevel: String {
        case notDetermined
        case fullAccess
        case writeOnly
        case denied
        case restricted
        case unknown

        var canRead: Bool {
            self == .fullAccess
        }

        var canWrite: Bool {
            self == .fullAccess || self == .writeOnly
        }

        var displayName: String {
            switch self {
            case .notDetermined: return "Not requested"
            case .fullAccess: return "Full access"
            case .writeOnly: return "Write only"
            case .denied: return "Denied"
            case .restricted: return "Restricted"
            case .unknown: return "Unknown"
            }
        }
    }

    enum CalendarError: LocalizedError, Equatable {
        case readAccessRequired
        case writeAccessRequired
        case missingTimeWindow
        case noWritableCalendar
        case exportMissing
        case exportChanged

        var errorDescription: String? {
            switch self {
            case .readAccessRequired:
                return "Calendar read access is required."
            case .writeAccessRequired:
                return "Calendar write access is required."
            case .missingTimeWindow:
                return "This plan does not have a scheduled time window."
            case .noWritableCalendar:
                return "No writable Apple Calendar is available."
            case .exportMissing:
                return "未找到原来的 Apple 日历记录，已保留本机安排。"
            case .exportChanged:
                return "Apple 日历记录已更改或无法核对，未覆盖原记录。"
            }
        }
    }

    private let eventStore = EKEventStore()
    var readingEnabled = true

    private(set) var accessLevel: AccessLevel = .notDetermined
    private(set) var calendarCount = 0
    private(set) var upcomingEvents: [AppleCalendarEvent] = []
    private(set) var lastError: String?

    init() {
        refreshAuthorizationStatus()
    }

    func refreshAuthorizationStatus() {
        let status = EKEventStore.authorizationStatus(for: .event)

        switch status {
        case .notDetermined:
            accessLevel = .notDetermined
        case .restricted:
            accessLevel = .restricted
        case .denied:
            accessLevel = .denied
        case .authorized:
            accessLevel = .fullAccess
        case .fullAccess:
            accessLevel = .fullAccess
        case .writeOnly:
            accessLevel = .writeOnly
        @unknown default:
            accessLevel = .unknown
        }
    }

    @discardableResult
    func requestFullAccess() async -> Bool {
        do {
            let granted = try await eventStore.requestFullAccessToEvents()
            refreshAuthorizationStatus()

            if granted {
                refreshCalendarInfo()
            }

            lastError = granted ? nil : "Calendar access was not granted."
            return granted
        } catch {
            refreshAuthorizationStatus()
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func requestWriteOnlyAccess() async -> Bool {
        do {
            let granted = try await eventStore.requestWriteOnlyAccessToEvents()
            refreshAuthorizationStatus()
            lastError = granted ? nil : "Calendar write access was not granted."
            return granted
        } catch {
            refreshAuthorizationStatus()
            lastError = error.localizedDescription
            return false
        }
    }

    func refreshCalendarInfo(daysAhead: Int = 7) {
        refreshAuthorizationStatus()

        guard readingEnabled, accessLevel.canRead else {
            calendarCount = 0
            upcomingEvents = []
            return
        }

        let calendars = eventStore.calendars(for: .event)
        calendarCount = calendars.count

        let start = Date()
        let end = Calendar.current.date(byAdding: .day, value: daysAhead, to: start) ?? start.addingTimeInterval(7 * 24 * 60 * 60)
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: calendars)

        upcomingEvents = eventStore.events(matching: predicate)
            .sorted { $0.startDate < $1.startDate }
            .prefix(20)
            .map { event in
                AppleCalendarEvent(
                    id: event.eventIdentifier ?? UUID().uuidString,
                    title: event.title ?? "Untitled",
                    startDate: event.startDate,
                    endDate: event.endDate,
                    calendarTitle: event.calendar.title
                )
            }
    }

    /// Busy-time requests exclude all-day events. Calendar screens include them.
    /// Returns an empty list when read access hasn't been granted.
    func events(from start: Date, to end: Date, includeAllDay: Bool = false,
                checkingExportsOf tasks: [RhythmTask] = []) -> [AppleCalendarEvent] {
        guard readingEnabled else { return [] }
        refreshAuthorizationStatus()

        guard accessLevel.canRead, start < end else { return [] }

        let calendars = eventStore.calendars(for: .event)
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: calendars)
        let linked = Set(tasks.compactMap(\.appleCalendarEventIdentifier))

        return eventStore.events(matching: predicate)
            .filter { includeAllDay || !$0.isAllDay }
            .sorted { $0.startDate < $1.startDate }
            .map { event in
                AppleCalendarEvent(
                    id: event.eventIdentifier ?? UUID().uuidString,
                    title: event.title ?? "Untitled",
                    startDate: event.startDate,
                    endDate: event.endDate,
                    calendarTitle: event.calendar.title,
                    isAllDay: event.isAllDay,
                    location: event.location,
                    exportRevision: linked.contains(event.eventIdentifier ?? "") ? CalendarExportRevision(event) : nil
                )
            }
    }

    static func isUnchangedExport(_ event: AppleCalendarEvent, for task: RhythmTask) -> Bool {
        // An old export that did not follow a local reschedule still occupies
        // its original slot. EventKit may drop fractional seconds on export.
        guard !task.buddyInbox,
              let start = task.windowStart, event.isAllDay == task.buddyAllDay,
              abs(event.startDate.timeIntervalSince(start)) < 1,
              abs(event.endDate.timeIntervalSince(exportEnd(for: task, start: start))) < 1 else { return false }
        return (try? validateExistingExport(for: task, id: event.id, revision: event.exportRevision)) != nil
    }

    /// Unverified IDs and recurring occurrences must remain obstacles. Compare
    /// against the snapshot used by this planning pass, not a second EventKit read.
    static func unchangedExportIDs(for tasks: [RhythmTask], in events: [AppleCalendarEvent]) -> Set<String> {
        let owners = Dictionary(grouping: tasks.compactMap { task in
            task.appleCalendarEventIdentifier.map { ($0, task) }
        }, by: { $0.0 })
        let grouped = Dictionary(grouping: events, by: \.id)
        return Set(grouped.compactMap { id, items in
            guard items.count == 1, let linked = owners[id], linked.count == 1,
                  isUnchangedExport(items[0], for: linked[0].1) else { return nil }
            return id
        })
    }

    static func validateExistingExport(for task: RhythmTask, id: String?, revision: CalendarExportRevision?) throws {
        guard let id, !id.isEmpty, id == task.appleCalendarEventIdentifier else { throw CalendarError.exportMissing }
        guard let revision, let synced = task.appleCalendarSyncedAt else { throw CalendarError.exportChanged }
        if let fingerprint = task.appleCalendarFingerprint {
            guard revision.modifiedAt == synced, revision.fingerprint == fingerprint else { throw CalendarError.exportChanged }
            return
        }
        // Legacy exports recorded the local clock after saving. Their original
        // Rhythm marker and a non-newer EventKit modification time are required.
        guard revision.modifiedAt <= synced else { throw CalendarError.exportChanged }
    }

    private static func exportEnd(for task: RhythmTask, start: Date) -> Date {
        let end = task.windowEnd ?? task.deadline
            ?? start.addingTimeInterval(TimeInterval(task.estimatedMinutes ?? 30) * 60)
        return end > start ? end : start.addingTimeInterval(15 * 60)
    }

    /// nil is reserved for first exports. Losing access or an EventKit identifier
    /// must never turn a previously linked task into a new calendar entry.
    static func exportTarget(for task: RhythmTask, access: AccessLevel, readingEnabled: Bool) throws -> String? {
        guard access.canWrite else { throw CalendarError.writeAccessRequired }
        guard let identifier = task.appleCalendarEventIdentifier else {
            guard task.appleCalendarSyncedAt == nil, task.appleCalendarFingerprint == nil else { throw CalendarError.exportMissing }
            return nil
        }
        guard readingEnabled, access.canRead else { throw CalendarError.readAccessRequired }
        guard !identifier.isEmpty else { throw CalendarError.exportMissing }
        return identifier
    }

    func upsertCalendarEvent(for task: RhythmTask) throws {
        refreshAuthorizationStatus()
        let target = try Self.exportTarget(for: task, access: accessLevel, readingEnabled: readingEnabled)
        guard let start = task.windowStart else {
            throw CalendarError.missingTimeWindow
        }

        let event: EKEvent
        if let target {
            guard let existing = eventStore.event(withIdentifier: target), existing.refresh() else {
                throw CalendarError.exportMissing
            }
            try Self.validateExistingExport(for: task, id: existing.eventIdentifier, revision: CalendarExportRevision(existing))
            event = existing
        } else {
            event = EKEvent(eventStore: eventStore)
            event.calendar = defaultWritableCalendar()
        }

        guard event.calendar?.allowsContentModifications == true else {
            throw CalendarError.noWritableCalendar
        }

        event.title = task.title
        event.isAllDay = task.buddyAllDay
        if task.buddyCalendarEntry { event.location = task.buddyLocation }
        event.startDate = start
        event.endDate = Self.exportEnd(for: task, start: start)
        event.notes = calendarNotes(for: task)

        do { try eventStore.save(event, span: .thisEvent, commit: true) }
        catch {
            // Discard the unsaved mutations before a later retry.
            eventStore.reset()
            throw error
        }
        let identifier = event.eventIdentifier ?? target
        let saved = readingEnabled && accessLevel.canRead
            ? identifier.flatMap { eventStore.event(withIdentifier: $0) } : nil
        let revision = CalendarExportRevision(saved ?? event)
        task.appleCalendarEventIdentifier = identifier
        // Prefer the revision read back from EventKit, not the app's wall clock.
        task.appleCalendarSyncedAt = revision?.modifiedAt ?? Date()
        // A missing baseline after a new write must not opt into the more
        // permissive timestamp-only migration path (nil).
        task.appleCalendarFingerprint = revision?.fingerprint ?? Data()
        task.markDirty()
    }

    func exportPlannedTasks(_ tasks: [RhythmTask]) -> CalendarExportResult {
        var result = CalendarExportResult()

        for task in tasks {
            guard task.windowStart != nil, task.status != .done else {
                result.skipped += 1
                continue
            }

            do {
                try upsertCalendarEvent(for: task)
                result.exported += 1
            } catch {
                result.failed += 1
                lastError = error.localizedDescription
            }
        }

        return result
    }

    private func defaultWritableCalendar() -> EKCalendar? {
        if let defaultCalendar = eventStore.defaultCalendarForNewEvents,
           defaultCalendar.allowsContentModifications {
            return defaultCalendar
        }

        return eventStore.calendars(for: .event).first { $0.allowsContentModifications }
    }

    private func calendarNotes(for task: RhythmTask) -> String {
        var parts = [CalendarExportRevision.marker]

        if let openingAction = task.openingAction {
            parts.append("第一步是\(openingAction)")
        }
        if let notes = task.notes {
            parts.append(notes)
        }

        return parts.joined(separator: "\n\n")
    }
}
