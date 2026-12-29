import FoundationModels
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

    @Test func idleCoachHasNoCachedResponse() {
        let center = ModelCenter()
        center.cancel()
        #expect(!center.busy)
        #expect(center.reply == nil)
        #expect(center.owner == nil)
    }
}

@MainActor
struct AccessRefreshTests {
    @Test func mapsAppleAvailability() {
        #expect(CoachAccess.Model(.unavailable(.deviceNotEligible)) == .deviceNotEligible)
        #expect(CoachAccess.Model(.unavailable(.modelNotReady)) == .modelNotReady)
        #expect(CoachAccess.Model(.unavailable(.appleIntelligenceNotEnabled)) == .appleIntelligenceNotEnabled)
        #expect(CoachAccess.Model(.available) == .available)
    }

    @Test func refreshChangesOnlyWhenTheSystemChanges() {
        final class Source {
            var model: CoachAccess.Model = .deviceNotEligible
        }
        let source = Source()
        let center = ModelCenter {
            CoachAccess(model: source.model, writingToolsSupported: true)
        }
        center.generate(.revise("He go."), for: UUID())
        #expect(!center.busy)
        #expect(center.reply == nil)
        #expect(center.access.model == .deviceNotEligible)
        source.model = .modelNotReady
        center.refresh()
        #expect(!center.access.canGenerate)
        source.model = .available
        center.refresh()
        #expect(center.access.canGenerate)
        #expect(center.appleIssue == nil)
    }
}
