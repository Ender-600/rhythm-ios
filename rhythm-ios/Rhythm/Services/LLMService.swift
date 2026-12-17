//
//  LLMService.swift
//  Rhythm
//
//  Backend client for parsing voice input.
//  Python backend owns LLM calls and agent orchestration.
//

import Foundation

private struct ParseIntentRequest: Encodable {
    let utterance: String
    let existingTasks: [ParseIntentTaskContext]
    let locale: String
    let timezone: String
    let localTime: String

    enum CodingKeys: String, CodingKey {
        case utterance
        case existingTasks = "existing_tasks"
        case locale
        case timezone
        case localTime = "local_time"
    }
}

@Observable
@MainActor
final class LLMService {
    // MARK: - Published State
    
    private(set) var isProcessing = false
    private(set) var lastError: LLMError?
    
    // MARK: - Private Properties
    
    private let session: URLSession
    private let baseURL: URL
    
    // MARK: - Types
    
    enum LLMError: LocalizedError {
        case networkError(String)
        case invalidResponse
        case parsingFailed(String)
        case rateLimited
        case serverError(Int)
        
        var errorDescription: String? {
            switch self {
            case .networkError(let msg):
                return "Network error: \(msg)"
            case .invalidResponse:
                return "Invalid response from AI"
            case .parsingFailed(let msg):
                return "Couldn't parse response: \(msg)"
            case .rateLimited:
                return "Too many requests. Please wait a moment."
            case .serverError(let code):
                return "Server error (\(code))"
            }
        }
    }

    // MARK: - Initialization
    
    init(baseURL: URL? = nil) {
        self.baseURL = baseURL ?? AppConfig.apiBaseURL
        
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = AppConfig.apiTimeout
        self.session = URLSession(configuration: config)
    }
    
    // MARK: - Main API
    
    /// Parse user's voice input and return all intents (supports multiple)
    func parseIntents(from utterance: String, existingTasks: [RhythmTask] = []) async -> VoiceIntentResult {
        isProcessing = true
        lastError = nil
        
        defer { isProcessing = false }

#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-BuddyUITest") {
            return generateFallbackIntentResult(from: utterance)
        }
#endif
        do {
            let response = try await callBackend(utterance: utterance, existingTasks: existingTasks)
            // Only supersede untyped legacy rules. Typed results, including a
            // request for clarification, must survive all the way to review.
            if response.source == "backend_fallback",
               !(response.createTasks ?? []).contains(where: { $0.itemType != nil || $0.deadline != nil || $0.timeKind == "window" }),
               !(response.updateTasks ?? []).contains(where: { $0.itemType != nil || $0.deadline != nil || $0.timeKind == "window" }),
               let parsed = BuddyLocalParser.parse(utterance) {
                return parsed
            }
            return response.toVoiceIntentResult(rawUtterance: utterance)
        } catch let error as LLMError {
            lastError = error
            return generateFallbackIntentResult(from: utterance)
        } catch {
            lastError = .networkError(error.localizedDescription)
            return generateFallbackIntentResult(from: utterance)
        }
    }
    
    /// Parse user's voice input and return single intent (legacy, uses first intent)
    func parseIntent(from utterance: String, existingTasks: [RhythmTask] = []) async -> VoiceIntent {
        let result = await parseIntents(from: utterance, existingTasks: existingTasks)
        
        if let firstCreate = result.createIntents.first {
            return .createTask(firstCreate)
        } else if let firstUpdate = result.updateIntents.first {
            return .updateTask(firstUpdate)
        } else {
            return .unknown(utterance)
        }
    }
    
    // MARK: - Backend Call
    
    private func callBackend(utterance: String, existingTasks: [RhythmTask]) async throws -> LLMIntentResponse {
        let url = baseURL.appendingPathComponent(AppConfig.parseEndpointPath)
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let now = Date()
        let body = ParseIntentRequest(
            utterance: utterance,
            existingTasks: ContextBuilder.parse(utterance, tasks: existingTasks, now: now),
            locale: Locale.current.identifier,
            timezone: TimeZone.current.identifier,
            localTime: ISO8601DateFormatter().string(from: now)
        )
        request.httpBody = try JSONEncoder().encode(body)
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse
        }
        
        switch httpResponse.statusCode {
        case 200...299:
            break
        case 429:
            throw LLMError.rateLimited
        default:
            throw LLMError.serverError(httpResponse.statusCode)
        }
        
        do {
            return try JSONDecoder().decode(LLMIntentResponse.self, from: data)
        } catch {
            throw LLMError.parsingFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Fallback Generation
    
    /// Generate fallback intents when LLM is unavailable (supports multiple)
    func generateFallbackIntentResult(from utterance: String) -> VoiceIntentResult {
        if let parsed = BuddyLocalParser.parse(utterance) { return parsed }
        var createIntents: [CreateTaskIntent] = []
        var updateIntents: [UpdateTaskIntent] = []
        
        // Split by common conjunctions to find multiple intents
        let segments = splitByConjunctions(utterance)
        
        for segment in segments {
            let segmentLower = segment.lowercased()
            var isUpdate = false
            
            // Check for update action keywords
            let updateKeywords: [(keywords: [String], action: TaskAction)] = [
                (["done", "finished", "complete", "completed", "完成", "做完"], .complete),
                (["start", "begin", "let's do", "开始", "做"], .start),
                (["pause", "stop", "暂停"], .pause),
                (["resume", "continue", "继续"], .resume),
                (["skip", "not today", "跳过"], .skip),
                (["delete", "remove", "cancel", "删除", "取消"], .delete),
                (["snooze", "later", "remind me later", "稍后", "等会"], .snooze),
                (["reschedule", "move", "改到", "推迟"], .reschedule)
            ]
            
            for (keywords, action) in updateKeywords {
                if let command = keywords.first(where: { segmentLower == $0 || segmentLower.hasPrefix($0 + " ") }) {
                    if action == .complete && segmentLower.contains(" by ") { continue }
                    let rest = String(segment.dropFirst(command.count)).trimmingCharacters(in: .whitespaces)
                    let target = action == .reschedule ? rest.components(separatedBy: " to ").first ?? rest : rest
                    let destination = action == .reschedule ? extractScheduleWindowFallback(from: segment) : nil
                    let targetQuery = TaskTargetQuery(
                        titleKeywords: extractKeywords(from: target),
                        reference: nil,
                        timeReference: nil,
                        statusFilter: nil,
                        priorityFilter: nil,
                        isMultiple: false,
                        rawDescription: target.isEmpty ? segment : target,
                        itemType: ItemRecognition.type(of: target)
                    )
                    
                    let intent = UpdateTaskIntent(
                        action: action,
                        targetQuery: targetQuery,
                        parameters: destination.map { ActionParameters(snoozeDuration: nil, snoozeUntil: nil,
                                                                     newSchedule: $0, reason: nil) },
                        rawUtterance: segment,
                        confidence: 0.4
                    )
                    updateIntents.append(intent)
                    isUpdate = true
                    break
                }
            }
            
            // If not an update, treat as create
            if !isUpdate && !segment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let policy = ItemRecognition.splitPolicy(segment)
                let title = extractTitleFallback(from: policy.title)
                let scheduleWindow = extractScheduleWindowFallback(from: segment)
                let priority = extractPriorityFallback(from: segment)
                
                // Only add if we have a reasonable title
                if title.count >= 2 {
                    let intent = CreateTaskIntent(
                        title: title,
                        scheduleWindow: scheduleWindow,
                        deadline: nil,
                        priority: priority,
                        note: nil,
                        rawUtterance: segment,
                        confidence: 0.3, movePolicy: policy.policy
                    )
                    createIntents.append(intent)
                }
            }
        }
        
        // If nothing was parsed, default to single create intent
        if createIntents.isEmpty && updateIntents.isEmpty {
            let title = extractTitleFallback(from: utterance)
            let scheduleWindow = extractScheduleWindowFallback(from: utterance)
            let priority = extractPriorityFallback(from: utterance)
            
            let intent = CreateTaskIntent(
                title: title,
                scheduleWindow: scheduleWindow,
                deadline: nil,
                priority: priority,
                note: nil,
                rawUtterance: utterance,
                confidence: 0.3
            )
            createIntents.append(intent)
        }
        
        return VoiceIntentResult(
            createIntents: createIntents,
            updateIntents: updateIntents,
            rawUtterance: utterance,
            confidence: 0.4,
            source: .device
        )
    }
    
    /// Split utterance by conjunctions to find multiple intents
    private func splitByConjunctions(_ text: String) -> [String] {
        // Common conjunctions in English and Chinese
        let conjunctions = [
            " and ", " then ", " also ", ", then ", ", and ",
            "然后", "还要", "顺便", "另外", "同时", "接着", "并且"
        ]
        
        var segments = [text]
        
        for conjunction in conjunctions {
            var newSegments: [String] = []
            for segment in segments {
                let parts = segment.components(separatedBy: conjunction)
                newSegments.append(contentsOf: parts)
            }
            segments = newSegments
        }
        
        return segments
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
    
    /// Generate a basic intent when LLM is unavailable (legacy single intent)
    private func generateFallbackIntent(from utterance: String) -> VoiceIntent {
        let result = generateFallbackIntentResult(from: utterance)
        
        if let firstCreate = result.createIntents.first {
            return .createTask(firstCreate)
        } else if let firstUpdate = result.updateIntents.first {
            return .updateTask(firstUpdate)
        } else {
            return .unknown(utterance)
        }
    }
    
    private func extractKeywords(from text: String) -> [String] {
        // Extract meaningful words (nouns, verbs) - simple implementation
        let stopWords = Set(["the", "a", "an", "to", "for", "my", "this", "that", "with", "and", "or", "is", "it", "i", "me"])
        let words = text.lowercased()
            .components(separatedBy: .whitespaces)
            .filter { $0.count > 2 && !stopWords.contains($0) }
        return Array(words.prefix(5))
    }
    
    private func extractTitleFallback(from text: String) -> String {
        // Simple title extraction: use first sentence or first 50 chars
        let sentences = text.components(separatedBy: CharacterSet(charactersIn: ".!?"))
        let firstSentence = sentences.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? text
        
        if firstSentence.count <= 50 {
            return firstSentence
        }
        
        let truncated = String(firstSentence.prefix(47))
        if let lastSpace = truncated.lastIndex(of: " ") {
            return String(truncated[..<lastSpace]) + "..."
        }
        return truncated + "..."
    }
    
    private func extractScheduleWindowFallback(from text: String) -> ScheduleWindow? {
        let lowercased = text.lowercased()
        let calendar = Calendar.current
        let now = Date()

        // Preserve a concrete clock even if a day word such as "tomorrow"
        // is also present. Never treat bare durations as appointments.
        let pattern = #"\b(?:(?:at|to)\s+)?([0-2]?\d)(?::([0-5]\d))?\s*(am|pm)?\b"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            for match in regex.matches(in: lowercased, range: NSRange(lowercased.startIndex..., in: lowercased)) {
                func part(_ i: Int) -> String {
                    Range(match.range(at: i), in: lowercased).map { String(lowercased[$0]) } ?? ""
                }
                let suffix = part(3)
                guard !suffix.isEmpty || !part(2).isEmpty || part(0).hasPrefix("at ") || part(0).hasPrefix("to "),
                      var hour = Int(part(1)), (0...23).contains(hour) else { continue }
                if !suffix.isEmpty {
                    guard (1...12).contains(hour) else { continue }
                    hour = hour % 12 + (suffix == "pm" ? 12 : 0)
                }
                let offset = lowercased.contains("tomorrow") ? 1 : 0
                guard let day = calendar.date(byAdding: .day, value: offset, to: now),
                      let start = calendar.date(bySettingHour: hour, minute: Int(part(2)) ?? 0, second: 0, of: day) else { return nil }
                return ScheduleWindow(start: start, end: nil, label: part(0), isFlexible: false)
            }
        }
        
        // Simple time pattern matching
        if lowercased.contains("tonight") || lowercased.contains("this evening") {
            var components = calendar.dateComponents([.year, .month, .day], from: now)
            components.hour = 19
            components.minute = 0
            let start = calendar.date(from: components)
            
            components.hour = 22
            let end = calendar.date(from: components)
            
            guard let start, let end else { return nil }
            return ScheduleWindow(start: start, end: nil, label: "This evening", isFlexible: true,
                                  allowedWindows: [DateInterval(start: start, end: end)])
        }
        
        if lowercased.contains("tomorrow morning") {
            guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) else { return nil }
            var components = calendar.dateComponents([.year, .month, .day], from: tomorrow)
            components.hour = 9
            components.minute = 0
            let start = calendar.date(from: components)
            
            components.hour = 12
            let end = calendar.date(from: components)
            
            guard let start, let end else { return nil }
            return ScheduleWindow(start: start, end: nil, label: "Tomorrow morning", isFlexible: true,
                                  allowedWindows: [DateInterval(start: start, end: end)])
        }
        
        if lowercased.contains("tomorrow") {
            guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) else { return nil }
            var components = calendar.dateComponents([.year, .month, .day], from: tomorrow)
            components.hour = 9
            components.minute = 0
            let start = calendar.date(from: components)
            
            return ScheduleWindow(start: start, end: nil, label: "Tomorrow", isFlexible: true,
                                  allowedWindows: calendar.dateInterval(of: .day, for: tomorrow).map { [$0] })
        }
        
        if lowercased.contains("this afternoon") {
            var components = calendar.dateComponents([.year, .month, .day], from: now)
            components.hour = 13
            components.minute = 0
            let start = calendar.date(from: components)
            
            components.hour = 17
            let end = calendar.date(from: components)
            
            guard let start, let end else { return nil }
            return ScheduleWindow(start: start, end: nil, label: "This afternoon", isFlexible: true,
                                  allowedWindows: [DateInterval(start: start, end: end)])
        }
        
        if lowercased.contains("later") || lowercased.contains("soon") {
            let start = calendar.date(byAdding: .hour, value: 1, to: now)
            return ScheduleWindow(start: start, end: nil, label: "Later", isFlexible: true)
        }
        
        return nil
    }
    
    private func extractPriorityFallback(from text: String) -> TaskPriority {
        let lowercased = text.lowercased()
        
        if lowercased.contains("urgent") || lowercased.contains("important") ||
           lowercased.contains("asap") || lowercased.contains("must") {
            return .urgent
        }
        
        if lowercased.contains("whenever") || lowercased.contains("if possible") ||
           lowercased.contains("low priority") || lowercased.contains("maybe") {
            return .low
        }
        
        return .normal
    }
}
