import Foundation
import Testing
@testable import Rhythm

@MainActor
struct IntentSourceTests {
    @Test func preservesProviderAndRuleSourcesWithoutGuessingFromConfidence() throws {
        func decode(_ source: String?) throws -> IntentParseSource? {
            var body: [String: Any] = ["confidence": 0.9, "create_tasks": [["title": "面试"]]]
            body["source"] = source
            let response = try JSONDecoder().decode(LLMIntentResponse.self,
                                                    from: JSONSerialization.data(withJSONObject: body))
            return response.toVoiceIntentResult(rawUtterance: "面试").source
        }

        #expect(try decode("llm") == .llm)
        #expect(try decode("backend_fallback") == .backendFallback)
        #expect(try decode(nil) == nil)
        #expect(try decode("unknown") == nil)
    }

    @Test func deviceParsersBothReportLocalSource() {
        let service = LLMService()
        #expect(service.generateFallbackIntentResult(from: "明天面试").source == .device)
        #expect(service.generateFallbackIntentResult(from: "interview tomorrow").source == .device)
    }
}
