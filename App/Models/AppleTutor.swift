import Foundation
import FoundationModels

@Generable
struct AppleFeedback {
    @Guide(description: "One complete corrected English sentence that preserves the original meaning.")
    var correction: String
    @Guide(description: "Explain the main grammar point in one short sentence.")
    var why: String
    @Guide(description: "A different, simple English sentence that demonstrates the same pattern.")
    var example: String
}

struct AppleTutor: LocalTutor {
    static var issue: String? {
        switch SystemLanguageModel.default.availability {
        case .available: return nil
        case .unavailable(.deviceNotEligible):
            return "The system model is unavailable on this device. You can use Gemma on a compatible iPhone."
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Enable Apple Intelligence in Settings, then return here."
        case .unavailable(.modelNotReady):
            return "iOS is preparing the model. Connect to Wi-Fi and try again later."
        case .unavailable(_):
            return "Check Apple Intelligence availability, language and region in Settings."
        @unknown default:
            return "The Apple model is currently unavailable."
        }
    }

    func reply(to task: TutorTask) async throws -> TutorResult {
        if let issue = Self.issue { throw CoachError.unavailable(issue) }
        try Task.checkCancellation()
        let session = LanguageModelSession(model: SystemLanguageModel.default) {
            "\(task.instructions)"
        }
        let prompt = Prompt { "\(task.content)" }
        let response = try await session.respond(
            to: prompt, generating: AppleFeedback.self,
            options: GenerationOptions(temperature: 0.2, maximumResponseTokens: 256)
        )
        try Task.checkCancellation()
        let value = response.content
        guard [value.correction, value.why, value.example].allSatisfy({
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }) else { throw CoachError.emptyOutput }
        return .formatted(CoachingNote(correction: value.correction,
                                       why: value.why, example: value.example))
    }
}
