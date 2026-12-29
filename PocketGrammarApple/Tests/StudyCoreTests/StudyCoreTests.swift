import Foundation
import Testing
#if SWIFT_PACKAGE
@testable import StudyCore
#else
@testable import PocketGrammar
#endif

struct StudyCoreTests {
    @Test func allQuestionsHaveUnambiguousKeys() throws {
        let lessons = try Lesson.load()
        #expect(lessons.count == 12)
        let cards = lessons.flatMap(\.cards)
        #expect(cards.count == 60)
        #expect(Set(cards.map(\.id)).count == 60)
        for lesson in lessons {
            #expect(lesson.items.count == 5)
            #expect(lesson.items.filter(\.typed).count == 2)
            for exercise in lesson.items {
                #expect(exercise.isValid)
                #expect(exercise.accepts(exercise.answer))
                #expect(!exercise.accepts(" "))
                #expect(!exercise.sentence.contains("___"))
                for alternative in exercise.alternates { #expect(exercise.accepts(alternative)) }
                for wrong in exercise.distractors { #expect(!exercise.accepts(wrong)) }
            }
        }
    }

    @Test func inputNormalizationIsConservative() throws {
        let cards = try Lesson.load().flatMap(\.cards)
        let twoWords = try #require(cards.first { $0.exercise.answer == "to call" })
        #expect(twoWords.exercise.accepts("  TO   call. \n"))
        #expect(!twoWords.exercise.accepts("call"))
        let contraction = try #require(cards.first { $0.exercise.answer == "can’t have been" })
        #expect(contraction.exercise.accepts("can't have been"))
        let alternative = try #require(cards.first { $0.exercise.alternates.contains("whether") })
        let result = Answer(card: alternative, response: "whether")
        #expect(result.correct)
        #expect(result.solution.contains("whether"))
    }

    @Test func roundCannotSkipOrScoreTwice() throws {
        let lesson = try #require(try Lesson.load().first)
        var round = PracticeRound(title: lesson.title, cards: lesson.cards)
        round.advance()
        #expect(round.index == 0)
        let blank = round.submit(" ")
        let unknown = round.submit("not an option")
        #expect(blank == nil)
        #expect(unknown == nil)
        let first = try #require(round.current)
        let wrong = try #require(first.exercise.distractors.first)
        let submitted = round.submit(wrong)
        let duplicate = round.submit(first.exercise.answer)
        #expect(submitted?.correct == false)
        #expect(duplicate == nil)
        #expect(round.answers.count == 1)
        round.advance()
        while let card = round.current {
            let next = round.submit(card.exercise.answer)
            let result = try #require(next)
            #expect(result.correct)
            round.advance()
        }
        #expect(round.current == nil)
        #expect(round.missed.map(\.id) == [first.id])
        #expect(round.answers.count == 5)
        let late = round.submit("again")
        #expect(late == nil)
    }

    @Test func retriesKeepAttemptHistoryButClearErrors() throws {
        let lesson = try #require(try Lesson.load().first)
        let card = try #require(lesson.cards.first)
        var history = StudyProgress()
        #expect(history.accuracy == nil)
        history.toggleSaved(card.id)
        history.record(Answer(card: card, response: "wrong"), day: "day1")
        #expect(history.missed(in: lesson.cards).map(\.id) == [card.id])
        #expect(history.outstanding(in: lesson).count == 4)
        history.record(Answer(card: card, response: card.exercise.answer), day: "day2")
        #expect(history.missed(in: lesson.cards).isEmpty)
        #expect(history.saved(in: lesson.cards).count == 1)
        #expect(history.accuracy == 50)
        #expect(history.daily == ["day1": 1, "day2": 1])
        #expect(history.count(in: lesson) == 1)
        let data = try JSONEncoder().encode(history)
        let decoded = try JSONDecoder().decode(StudyProgress.self, from: data)
        #expect(history == decoded)
        history.toggleSaved(card.id)
        #expect(history.saved(in: lesson.cards).isEmpty)
    }

    @Test func dayBoundaryUsesLocalTime() throws {
        let instant = Date(timeIntervalSince1970: 0)
        let west = try #require(TimeZone(secondsFromGMT: -8 * 3600))
        let east = try #require(TimeZone(secondsFromGMT: 8 * 3600))
        #expect(StudyProgress.dayKey(instant, zone: west) == "1969-12-31")
        #expect(StudyProgress.dayKey(instant, zone: east) == "1970-1-1")
    }

    @Test func revisionPromptKeepsUserTextInJSON() throws {
        let sample = "She said \"yes\".\nThen left."
        let prompt = TutorTask.revise(sample)
        let line = try #require(prompt.content.split(separator: "\n").last)
        let fields = try JSONDecoder().decode([String: String].self, from: Data(line.utf8))
        #expect(fields == ["studentText": sample])
        #expect(!prompt.instructions.contains(sample))
    }

    @Test func coachContextIncludesTheReference() throws {
        let card = try #require(try Lesson.load().first?.cards.first)
        let request = TutorTask.explain(Answer(card: card, response: "send"))
        #expect(request.content.contains(card.exercise.sentence))
        #expect(request.content.contains("learnerAnswer"))
        let quoted = TutorTask.revise("She said \"yes\".\nThen left.")
        #expect(quoted.content.contains("\\\"yes\\\".\\nThen left."))
    }
}

struct CoachAccessTests {
    @Test func directAccessTakesPriority() {
        for supported in [true, false] {
            let access = CoachAccess(model: .available, writingToolsSupported: supported)
            #expect(access.canGenerate)
            #expect(!access.offerWritingTools)
            #expect(access.model.explanation == nil)
        }
    }

    @Test func onlyGenuineDirectAccessPermitsGeneration() {
        let blocked: [CoachAccess.Model] = [
            .deviceNotEligible, .appleIntelligenceNotEnabled, .modelNotReady, .other("newReason")
        ]
        for state in blocked {
            for supported in [true, false] {
                let access = CoachAccess(model: state, writingToolsSupported: supported)
                #expect(!access.canGenerate)
                #expect(access.offerWritingTools == supported)
                #expect(access.model.explanation != nil)
            }
        }
    }

    @Test func eligibilityAndDownloadRemainDistinct() {
        #expect(CoachAccess.Model.deviceNotEligible.code == "deviceNotEligible")
        #expect(CoachAccess.Model.modelNotReady.code == "modelNotReady")
        #expect(CoachAccess.Model.other("newReason").code == "newReason")
        #expect(CoachAccess.Model.deviceNotEligible.explanation != CoachAccess.Model.modelNotReady.explanation)
    }
}
