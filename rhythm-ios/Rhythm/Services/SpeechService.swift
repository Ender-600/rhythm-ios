//
//  SpeechService.swift
//  Rhythm
//
//  Voice input service using Speech framework
//  Supports tap-to-record and press-and-hold modes
//

import Foundation
import Speech
import AVFoundation

@Observable
final class SpeechService: @unchecked Sendable {
    // MARK: - Published State
    
    private(set) var isRecording = false
    private(set) var transcript = ""
    private(set) var partialTranscript = ""
    private(set) var recordingDuration: TimeInterval = 0
    private(set) var audioLevel: Float = 0
    private(set) var error: SpeechError?
    private(set) var permissionStatus: PermissionStatus = .unknown
    
    // MARK: - Private Properties
    
    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var speechRecognizer: SFSpeechRecognizer?
    
    private var recordingStartTime: Date?
    private var durationTimer: Timer?
    private var sessionID: UUID?
    private var hasInputTap = false
    
    // MARK: - Types
    
    enum PermissionStatus {
        case unknown
        case authorized
        case denied
        case restricted
        case notDetermined
        
        var canRecord: Bool {
            self == .authorized
        }
        
        var friendlyMessage: String {
            switch self {
            case .unknown:
                return "Checking permissions..."
            case .authorized:
                return "Ready to listen"
            case .denied:
                return "Voice input needs your permission. You can enable it in Settings."
            case .restricted:
                return "Voice input isn't available on this device."
            case .notDetermined:
                return "Tap to allow voice input"
            }
        }
    }
    
    enum SpeechError: LocalizedError {
        case noPermission
        case recognizerUnavailable
        case audioSessionFailed(String)
        case recordingFailed(String)
        case recognitionFailed(String)
        
        var errorDescription: String? {
            switch self {
            case .noPermission:
                return "Voice input needs permission to work."
            case .recognizerUnavailable:
                return "Speech recognition isn't available right now. Please try again."
            case .audioSessionFailed(let detail):
                return "Couldn't set up audio: \(detail)"
            case .recordingFailed(let detail):
                return "Recording issue: \(detail)"
            case .recognitionFailed(let detail):
                return "Couldn't understand that: \(detail)"
            }
        }
        
        var recoverySuggestion: String? {
            switch self {
            case .noPermission:
                return "Open Settings to enable microphone and speech recognition access."
            case .recognizerUnavailable:
                return "Check your internet connection and try again."
            case .audioSessionFailed, .recordingFailed:
                return "Make sure no other app is using the microphone."
            case .recognitionFailed:
                return "Try speaking more clearly, or tap to try again."
            }
        }
    }
    
    // MARK: - Initialization
    
    init() {
        setupRecognizer()
    }
    
    private func setupRecognizer() {
        let locale = AppConfig.speechLocale
        speechRecognizer = SFSpeechRecognizer(locale: locale)
        
        // Check initial status
        Task { @MainActor in
            await checkPermissions()
        }
    }
    
    // MARK: - Permissions
    
    @MainActor
    func checkPermissions() async {
        // Check speech recognition
        let speechStatus = SFSpeechRecognizer.authorizationStatus()
        
        switch speechStatus {
        case .authorized:
            // Also check microphone
            let micStatus = AVAudioApplication.shared.recordPermission
            switch micStatus {
            case .granted:
                permissionStatus = .authorized
            case .denied:
                permissionStatus = .denied
            case .undetermined:
                permissionStatus = .notDetermined
            @unknown default:
                permissionStatus = .unknown
            }
        case .denied:
            permissionStatus = .denied
        case .restricted:
            permissionStatus = .restricted
        case .notDetermined:
            permissionStatus = .notDetermined
        @unknown default:
            permissionStatus = .unknown
        }
    }
    
    @MainActor
    func requestPermissions() async -> Bool {
        // Request speech recognition
        let speechGranted = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        
        guard speechGranted else {
            permissionStatus = .denied
            return false
        }

        guard !Task.isCancelled else { return false }
        // Request microphone
        let micGranted = await AVAudioApplication.requestRecordPermission()
        
        if micGranted {
            permissionStatus = .authorized
            return true
        } else {
            permissionStatus = .denied
            return false
        }
    }
    
    // MARK: - Recording Control
    
    @MainActor
    func startRecording(locale: Locale? = nil) async {
        guard !isRecording else { return }
        let id = UUID()
        sessionID = id
        await checkPermissions()
        guard sessionID == id, !Task.isCancelled else { return }
        // Check and request permission if needed
        if !permissionStatus.canRecord {
            if permissionStatus == .notDetermined {
                _ = await requestPermissions()
            }
            guard sessionID == id, !Task.isCancelled else { return }
            guard permissionStatus.canRecord else {
                error = .noPermission
                return
            }
        }
        guard sessionID == id, !Task.isCancelled else { return }
        let requestedLocale = locale ?? AppConfig.speechLocale
        if requestedLocale != speechRecognizer?.locale {
            speechRecognizer = SFSpeechRecognizer(locale: requestedLocale)
        }
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            error = .recognizerUnavailable
            return
        }
        
        // Clear previous state
        error = nil
        transcript = ""
        partialTranscript = ""
        recordingDuration = 0
        
        do {
            try setupAudioSession()
            try startAudioEngine(session: id)
            isRecording = true
            recordingStartTime = Date()
            startDurationTimer()
        } catch let err as SpeechError {
            cancelRecording()
            error = err
        } catch {
            cancelRecording()
            self.error = .recordingFailed(error.localizedDescription)
        }
    }
    
    /// End the audio first. The recognizer may need another moment to return
    /// the last few words. A partial transcript remains usable if it times out.
    @MainActor
    func finishTranscription() async {
        guard let session = sessionID, isRecording else { return }
        stopDurationTimer()
        detachInput(keepRecognition: true)
        if let start = recordingStartTime {
            recordingDuration = Date().timeIntervalSince(start)
            recordingStartTime = nil
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        try? AVAudioSession.sharedInstance().setActive(false)
        for _ in 0..<24 {
            guard sessionID == session, !Task.isCancelled else { return }
            if !transcript.isEmpty || error != nil { break }
            try? await Task.sleep(for: .milliseconds(50))
        }
        guard sessionID == session else { return }
        stopRecording()
    }

    @MainActor
    func stopRecording() {
        stopDurationTimer()
        detachInput()
        recognitionRequest?.endAudio()
        
        // Calculate final duration
        if let start = recordingStartTime {
            recordingDuration = Date().timeIntervalSince(start)
        }
        
        // Finalize transcript
        if !partialTranscript.isEmpty {
            transcript = partialTranscript
        }
        
        isRecording = false
        recordingStartTime = nil
        
        // Clean up
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        audioEngine = nil
        
        // Deactivate audio session
        try? AVAudioSession.sharedInstance().setActive(false)
    }
    
    @MainActor
    func cancelRecording() {
        stopDurationTimer()
        detachInput()
        recognitionTask?.cancel()
        
        transcript = ""
        partialTranscript = ""
        recordingDuration = 0
        isRecording = false
        recordingStartTime = nil
        
        recognitionTask = nil
        recognitionRequest = nil
        audioEngine = nil
        
        try? AVAudioSession.sharedInstance().setActive(false)
    }
    
    // MARK: - Private Helpers
    
    private func detachInput(keepRecognition: Bool = false) {
        if !keepRecognition { sessionID = nil }
        audioLevel = 0
        audioEngine?.stop()
        if hasInputTap {
            audioEngine?.inputNode.removeTap(onBus: 0)
            hasInputTap = false
        }
    }

    private func setupAudioSession() throws {
        let audioSession = AVAudioSession.sharedInstance()
        
        do {
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            throw SpeechError.audioSessionFailed(error.localizedDescription)
        }
    }
    
    private func startAudioEngine(session id: UUID) throws {
        audioEngine = AVAudioEngine()
        
        guard let audioEngine = audioEngine else {
            throw SpeechError.recordingFailed("Couldn't create audio engine")
        }
        
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        
        guard let recognitionRequest = recognitionRequest else {
            throw SpeechError.recordingFailed("Couldn't create recognition request")
        }
        
        recognitionRequest.shouldReportPartialResults = true
        recognitionRequest.addsPunctuation = true
        
        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        
        guard recordingFormat.channelCount > 0, recordingFormat.sampleRate > 0 else {
            throw SpeechError.recordingFailed("No audio input")
        }
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { @Sendable [weak self] buffer, _ in
            recognitionRequest.append(buffer)
            guard let self, let samples = buffer.floatChannelData?[0] else { return }
            var peak: Float = 0
            for i in stride(from: 0, to: Int(buffer.frameLength), by: 8) {
                peak = max(peak, abs(samples[i]))
            }
            let level = min(1, sqrt(peak * 3))
            Task { @MainActor in
                guard self.sessionID == id else { return }
                self.audioLevel = level
            }
        }
        hasInputTap = true
        
        audioEngine.prepare()
        
        do {
            try audioEngine.start()
        } catch {
            throw SpeechError.recordingFailed(error.localizedDescription)
        }
        
        // Start recognition
        recognitionTask = speechRecognizer?.recognitionTask(with: recognitionRequest) { @Sendable [weak self] result, error in
            guard let self else { return }
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal == true
            Task { @MainActor in
                guard self.sessionID == id else { return }
                if let text {
                    self.partialTranscript = text
                    if isFinal { self.transcript = text }
                }
                
                if let error = error {
                    // Don't report cancellation errors
                    let nsError = error as NSError
                    if nsError.domain != "kAFAssistantErrorDomain" || nsError.code != 216 {
                        self.error = .recognitionFailed(error.localizedDescription)
                    }
                }
            }
        }
    }
    
    private func startDurationTimer() {
        durationTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                if let start = self.recordingStartTime {
                    self.recordingDuration = Date().timeIntervalSince(start)
                    
                    // Auto-stop at max duration
                    if self.recordingDuration >= AppConfig.maxRecordingDuration {
                        self.stopRecording()
                    }
                }
            }
        }
    }
    
    private func stopDurationTimer() {
        durationTimer?.invalidate()
        durationTimer = nil
    }
}

// MARK: - Convenience Extensions

extension SpeechService {
    /// Current transcript (partial or final)
    var currentTranscript: String {
        transcript.isEmpty ? partialTranscript : transcript
    }
    
    /// Whether there's any transcript content
    var hasTranscript: Bool {
        !currentTranscript.isEmpty
    }
    
    /// Formatted recording duration
    var formattedDuration: String {
        let seconds = Int(recordingDuration)
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

