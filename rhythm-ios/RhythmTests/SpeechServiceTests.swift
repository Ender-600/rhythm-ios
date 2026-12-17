import AVFoundation
import Foundation
import Testing
@testable import Rhythm

@MainActor struct SpeechServiceTests {
    private func audioFailure(_ code: AVAudioSession.ErrorCode) -> NSError {
        NSError(domain: NSOSStatusErrorDomain, code: Int(code.rawValue))
    }

    @Test func siriCanReleaseMicrophoneDuringHandoff() async throws {
        var attempts = 0
        try await SpeechService.activateAudioSession(while: { true }) {
            attempts += 1
            if attempts == 1 { throw audioFailure(.siriIsRecording) }
        }
        #expect(attempts == 2)
    }

    @Test func persistentInterruptionIsBounded() async throws {
        var attempts = 0
        do {
            try await SpeechService.activateAudioSession(while: { true }) {
                attempts += 1
                throw audioFailure(.insufficientPriority)
            }
            Issue.record("An occupied microphone should not report success")
        } catch SpeechService.SpeechError.audioSessionFailed { }
        #expect(attempts == 3)
    }

    @Test func unrelatedErrorsAreNeverRetried() async throws {
        let unrelated = NSError(domain: "other", code: Int(AVAudioSession.ErrorCode.siriIsRecording.rawValue))
        for failure in [audioFailure(.incompatibleCategory), audioFailure(.missingEntitlement), unrelated] {
            var attempts = 0
            do {
                try await SpeechService.activateAudioSession(while: { true }) {
                    attempts += 1
                    throw failure
                }
                Issue.record("Expected audio session failure")
            } catch SpeechService.SpeechError.audioSessionFailed { }
            #expect(attempts == 1)
        }
    }

    @Test func replacedSessionCannotAcquireMicrophoneOnRetry() async throws {
        var current = true
        var attempts = 0
        do {
            try await SpeechService.activateAudioSession(while: { current }) {
                attempts += 1
                current = false
                throw audioFailure(.siriIsRecording)
            }
            Issue.record("A stale session must be cancelled")
        } catch is CancellationError { }
        #expect(attempts == 1)
    }
}
