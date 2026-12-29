import Foundation
#if !targetEnvironment(simulator)
import MLX
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import Tokenizers
#endif

/// Reuse weights across edits. Each exercise gets its own clean context.
actor GemmaTutor: LocalTutor {
    #if targetEnvironment(simulator)
    func unload() {}
    func isLoaded() -> Bool { false }
    #else
    private var container: ModelContainer?
    private var validated = false

    func unload() {
        container = nil
        Memory.clearCache()
    }

    func isLoaded() -> Bool { container != nil }
    #endif

    func reply(to task: TutorTask) async throws -> TutorResult {
        #if targetEnvironment(simulator)
        throw CoachError.unavailable("Run Gemma on a physical iPhone. Lessons work in the simulator.")
        #else
        try Task.checkCancellation()
        guard GemmaFiles.installed else { throw CoachError.notInstalled }
        if !validated {
            try GemmaFiles.validate(at: GemmaFiles.directory)
            validated = true
        }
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
