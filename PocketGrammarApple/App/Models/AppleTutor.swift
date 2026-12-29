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

extension CoachAccess.Model {
    init(_ status: SystemLanguageModel.Availability) {
        switch status {
        case .available: self = .available
        case .unavailable(let reason):
            switch reason {
            case .deviceNotEligible: self = .deviceNotEligible
            case .appleIntelligenceNotEnabled: self = .appleIntelligenceNotEnabled
            case .modelNotReady: self = .modelNotReady
            @unknown default: self = .other(String(describing: reason))
            }
        }
    }
}

struct AppleTutor: Sendable {
    func reply(to task: TutorTask) async throws -> CoachingNote {
        let model = SystemLanguageModel.default
        let status = CoachAccess.Model(model.availability)
        if let issue = status.explanation { throw CoachError.unavailable(issue) }
        try Task.checkCancellation()
        let session = LanguageModelSession(model: model) {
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
        return CoachingNote(correction: value.correction, why: value.why, example: value.example)
    }
}
