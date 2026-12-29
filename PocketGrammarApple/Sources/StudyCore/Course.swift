import Foundation

struct Lesson: Decodable, Identifiable, Sendable {
    let id: String
    let title: String
    let level: String
    let icon: String
    let rule: String
    let example: String
    let note: String
    let items: [Exercise]

    var cards: [StudyCard] {
        items.map { StudyCard(lesson: title, exercise: $0) }
    }

    static func load() throws -> [Lesson] {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: "Course", withExtension: "json") else {
            throw CourseError.invalidContent
        }
        let lessons = try JSONDecoder().decode([Lesson].self, from: Data(contentsOf: url))
        let items = lessons.flatMap(\.items)
        guard !lessons.isEmpty,
              Set(lessons.map(\.id)).count == lessons.count,
              lessons.allSatisfy({ !$0.items.isEmpty }),
              Set(items.map(\.id)).count == items.count,
              items.allSatisfy(\.isValid) else {
            throw CourseError.invalidContent
        }
        return lessons
    }
}

enum CourseError: Error { case invalidContent }

struct Exercise: Decodable, Identifiable, Sendable {
    let id: String
    let gap: String
    let answer: String
    let alternates: [String]
    let distractors: [String]
    let cue: String?
    let reason: String

    var sentence: String { filling(answer) }
    var typed: Bool { distractors.isEmpty }
    var isValid: Bool {
        !id.isEmpty && !answer.isEmpty && !reason.isEmpty &&
        gap.components(separatedBy: "___").count == 2 &&
        (typed ? !(cue ?? "").isEmpty :
            cue == nil && Set(distractors).count == distractors.count &&
            !distractors.contains(where: { accepts($0) }))
    }

    func filling(_ choice: String) -> String {
        gap.replacingOccurrences(of: "___", with: choice)
    }

    func accepts(_ input: String) -> Bool { match(input) != nil }

    func match(_ input: String) -> String? {
        let value = Self.normalized(input)
        guard !value.isEmpty else { return nil }
        return ([answer] + alternates).first { Self.normalized($0) == value }
    }

    private static func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "’", with: "'")
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: ".,?!"))
    }
}

struct StudyCard: Identifiable, Sendable {
    let lesson: String
    let exercise: Exercise
    var id: String { exercise.id }
}

struct Answer: Sendable {
    let card: StudyCard
    let response: String
    var correct: Bool { card.exercise.accepts(response) }
    var solution: String {
        let item = card.exercise
        return item.filling(item.match(response) ?? item.answer)
    }
}

/// Each round freezes its cards. Clearing an error cannot skip the next item.
struct PracticeRound: Identifiable {
    let id = UUID()
    let title: String
    let cards: [StudyCard]
    private(set) var index = 0
    private(set) var answers: [Answer] = []
    private(set) var choices: [String] = []

    init(title: String, cards: [StudyCard]) {
        self.title = title
        self.cards = cards
        shuffleChoices()
    }

    var current: StudyCard? { cards.indices.contains(index) ? cards[index] : nil }
    var checked: Answer? { answers.indices.contains(index) ? answers[index] : nil }
    var missed: [StudyCard] { answers.filter { !$0.correct }.map(\.card) }

    mutating func submit(_ text: String) -> Answer? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let current, checked == nil, !value.isEmpty,
              current.exercise.typed || choices.contains(value) else { return nil }
        let result = Answer(card: current, response: value)
        answers.append(result)
        return result
    }

    mutating func advance() {
        guard checked != nil else { return }
        index += 1
        shuffleChoices()
    }

    private mutating func shuffleChoices() {
        guard let q = current?.exercise, !q.typed else {
            choices = []
            return
        }
        choices = ([q.answer] + q.distractors).shuffled()
    }
}
