import Foundation

struct StudyProgress: Codable, Equatable, Sendable {
    private(set) var lastCorrect: [String: Bool] = [:]
    private(set) var bookmarks = Set<String>()
    private(set) var attempts = 0
    private(set) var right = 0
    private(set) var daily: [String: Int] = [:]

    var accuracy: Int? {
        attempts > 0 ? Int((100 * Double(right) / Double(attempts)).rounded()) : nil
    }

    mutating func record(_ answer: Answer, day: String) {
        lastCorrect[answer.card.id] = answer.correct
        attempts += 1
        if answer.correct { right += 1 }
        daily[day, default: 0] += 1
    }

    mutating func toggleSaved(_ id: String) {
        if !bookmarks.insert(id).inserted { bookmarks.remove(id) }
    }

    func outstanding(in lesson: Lesson) -> [StudyCard] {
        lesson.cards.filter { lastCorrect[$0.id] == nil }
    }

    func count(in lesson: Lesson) -> Int {
        lesson.items.count - outstanding(in: lesson).count
    }

    func missed(in cards: [StudyCard]) -> [StudyCard] {
        cards.filter { lastCorrect[$0.id] == false }
    }

    func saved(in cards: [StudyCard]) -> [StudyCard] {
        cards.filter { bookmarks.contains($0.id) }
    }

    static func dayKey(_ date: Date, zone: TimeZone = .current) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = zone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
}
