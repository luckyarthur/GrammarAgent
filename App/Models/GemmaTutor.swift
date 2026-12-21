import Foundation
import MLX
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import Tokenizers

/// Reuse weights across edits. Each exercise gets its own clean context.
actor GemmaTutor: LocalTutor {
    private var container: ModelContainer?

    func unload() {
        container = nil
        #if !targetEnvironment(simulator)
        Memory.clearCache()
        #endif
    }

    func isLoaded() -> Bool { container != nil }

    func reply(to task: TutorTask) async throws -> TutorResult {
        #if targetEnvironment(simulator)
        throw CoachError.unavailable("Run Gemma on a physical iPhone. Lessons work in the simulator.")
        #else
        try Task.checkCancellation()
        guard GemmaFiles.installed else { throw CoachError.notInstalled }
        if container == nil {
            let model = try await LLMModelFactory.shared.loadContainer(
                from: GemmaFiles.directory, using: #huggingFaceTokenizerLoader()
            )
            try Task.checkCancellation()
            container = model
        }
        guard let container else { throw CoachError.notInstalled }
        let chat = ChatSession(container)
        chat.generateParameters.maxTokens = 256
        chat.generateParameters.temperature = 0.2
        let text = try await chat.respond(to: task.gemmaPrompt)
        try Task.checkCancellation()
        return try TutorResult.parseGemma(text)
        #endif
    }
}
