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

    @Test func bothModeRunsInStableOrder() {
        #expect(CoachSelection.compare.engines == [.apple, .gemma])
        #expect(CoachSelection.apple.engines == [.apple])
        #expect(CoachSelection.gemma.engines == [.gemma])
    }
}
