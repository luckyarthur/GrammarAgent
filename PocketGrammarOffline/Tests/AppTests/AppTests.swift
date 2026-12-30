import Foundation
import Testing
@testable import PocketGrammar

@MainActor
struct AppTests {
    @Test func progressSurvivesRelaunchAndResets() throws {
        let name = "PocketGrammarTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let app = StudyStore(defaults: defaults)
        let card = try #require(app.cards.first)
        app.bookmark(card)
        app.record(Answer(card: card, response: "miss"))
        let restored = StudyStore(defaults: defaults)
        #expect(restored.covered == 1)
        #expect(restored.mistakes.map(\.id) == [card.id])
        #expect(restored.favorites.map(\.id) == [card.id])
        restored.reset()
        let cleared = StudyStore(defaults: defaults)
        #expect(cleared.progress == StudyProgress())
    }

    @Test func rejectsIncompleteOrCorruptGemmaWeights() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        #expect(!GemmaFiles.present(at: folder))
        for name in GemmaFiles.requiredFiles where name.hasSuffix(".json") {
            try Data("{}".utf8).write(to: folder.appending(path: name))
        }
        let weights = folder.appending(path: "model.safetensors")
        try Data("version https://git-lfs.github.com/spec/v1".utf8).write(to: weights)
        #expect(!GemmaFiles.present(at: folder))
        #expect(throws: CoachError.self) { try GemmaFiles.validate(at: folder) }
        try Data(repeating: 1, count: 1_100_000).write(to: weights)
        #expect(GemmaFiles.present(at: folder))
        #expect(throws: CoachError.self) { try GemmaFiles.validate(at: folder) }
    }

    @Test func bothModeRunsInStableOrder() {
        #expect(CoachSelection.compare.engines == [.apple, .gemma])
        #expect(CoachSelection.apple.engines == [.apple])
        #expect(CoachSelection.gemma.engines == [.gemma])
    }

    @Test func firstLaunchSelectsGemmaIfAppleIsUnavailable() {
        #expect(CoachSelection.initial(saved: nil, appleAvailable: false, gemmaAvailable: true) == .gemma)
        #expect(CoachSelection.initial(saved: nil, appleAvailable: true, gemmaAvailable: true) == .apple)
        #expect(CoachSelection.initial(saved: nil, appleAvailable: false, gemmaAvailable: false) == .apple)
        #expect(CoachSelection.initial(saved: "Both", appleAvailable: false, gemmaAvailable: true) == .compare)
        #expect(CoachSelection.initial(saved: "Apple", appleAvailable: false, gemmaAvailable: true) == .apple)
    }
}
