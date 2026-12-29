import Foundation
import Observation
import FoundationModels
import UIKit

struct CoachReply: Identifiable {
    let id = UUID()
    let result: Result<CoachingNote, Error>
    let duration: TimeInterval
}

@MainActor @Observable
final class ModelCenter {
    private let tutor = AppleTutor()
    @ObservationIgnored private var job: Task<Void, Never>?
    private(set) var busy = false
    private(set) var stopping = false
    @ObservationIgnored private let readAccess: @MainActor () -> CoachAccess
    private(set) var access: CoachAccess
    private(set) var checkedAt = Date()
    var appleIssue: String? { access.model.explanation }
    private(set) var owner: UUID?
    private(set) var reply: CoachReply?

    init(readAccess: @escaping @MainActor () -> CoachAccess = {
        CoachAccess(
            model: .init(SystemLanguageModel.default.availability),
            writingToolsSupported: UIWritingToolsCoordinator.isWritingToolsAvailable
        )
    }) {
        self.readAccess = readAccess
        self.access = readAccess()
    }

    func refresh() {
        access = readAccess()
        checkedAt = Date()
        #if DEBUG
        print("Foundation Models:", access.model.code, "Writing Tools support:", access.writingToolsSupported)
        #endif
    }

    func generate(_ task: TutorTask, for screen: UUID) {
        guard !busy else { return }
        refresh()
        reply = nil
        guard access.canGenerate else { return }
        owner = screen
        busy = true
        job = Task {
            defer {
                busy = false
                stopping = false
                job = nil
            }
            let start = ContinuousClock.now
            let result: Result<CoachingNote, Error>
            do {
                result = .success(try await tutor.reply(to: task))
            } catch {
                result = .failure(error)
                refresh()
            }
            guard !Task.isCancelled, owner == screen else { return }
            let elapsed = start.duration(to: .now).components
            reply = CoachReply(result: result,
                               duration: Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18)
        }
    }

    func cancel() {
        guard let job else { return }
        stopping = true
        job.cancel()
    }

    func clear(for screen: UUID) {
        guard owner == screen else { return }
        cancel()
        owner = nil
        reply = nil
    }
}
