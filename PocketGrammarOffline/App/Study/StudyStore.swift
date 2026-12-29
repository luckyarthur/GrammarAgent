import Foundation
import Observation

@MainActor @Observable
final class StudyStore {
    let lessons: [Lesson]
    let cards: [StudyCard]
    private(set) var progress: StudyProgress
    private static let key = "pocketGrammar.study.v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let content = (try? Lesson.load()) ?? []
        lessons = content
        cards = content.flatMap(\.cards)
        if let data = defaults.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(StudyProgress.self, from: data) {
            progress = saved
        } else {
            progress = StudyProgress()
        }
    }

    var next: Lesson? { lessons.first { !progress.outstanding(in: $0).isEmpty } }
    var covered: Int { cards.filter { progress.lastCorrect[$0.id] != nil }.count }
    var mistakes: [StudyCard] { progress.missed(in: cards) }
    var favorites: [StudyCard] { progress.saved(in: cards) }

    func record(_ answer: Answer) {
        progress.record(answer, day: StudyProgress.dayKey(.now))
        save()
    }

    func bookmark(_ card: StudyCard) {
        progress.toggleSaved(card.id)
        save()
    }

    func reset() {
        progress = StudyProgress()
        defaults.removeObject(forKey: Self.key)
    }

    private func save() {
        if let encoded = try? JSONEncoder().encode(progress) {
            defaults.set(encoded, forKey: Self.key)
        }
    }
}
