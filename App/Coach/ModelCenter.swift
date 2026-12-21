import Foundation
import Observation

struct CoachReply: Identifiable {
    let id: Engine
    let result: Result<TutorResult, Error>
    let duration: TimeInterval
}

@MainActor @Observable
final class ModelCenter {
    private static let preference = "coach.selection"
    enum Activity: Equatable {
        case generating(Engine), installing, releasing
    }

    private let files = GemmaFiles()
    private let apple = AppleTutor()
    private let gemma = GemmaTutor()
    @ObservationIgnored private var job: Task<Void, Never>?
    @ObservationIgnored private var installation = UUID()
    private(set) var activity: Activity?
    private(set) var installed = GemmaFiles.installed
    private(set) var inMemory = false
    private(set) var appleIssue = AppleTutor.issue
    private(set) var installMessage = ""
    private(set) var fileError: String?
    private(set) var stopping = false
    private(set) var owner: UUID?
    private(set) var replies: [CoachReply] = []
    var selection: CoachSelection {
        didSet { UserDefaults.standard.set(selection.rawValue, forKey: Self.preference) }
    }

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.preference) ?? ""
        selection = CoachSelection(rawValue: saved) ?? (AppleTutor.issue == nil ? .apple : .gemma)
    }

    var busy: Bool { activity != nil }
    var canDownload: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return true
        #endif
    }

    func refresh() {
        appleIssue = AppleTutor.issue
        installed = GemmaFiles.installed
    }

    func issue(for engine: Engine) -> String? {
        switch engine {
        case .apple: return appleIssue
        case .gemma:
            if !canDownload { return "Use a physical iPhone to run Gemma." }
            return installed ? nil : "Gemma needs a one-time download of about 772 MB."
        }
    }

    /// Hold one slot until the previous generation or file operation has fully unwound.
    func generate(_ task: TutorTask, for screen: UUID) {
        guard !busy else { return }
        refresh()
        let order = selection.engines
        guard let first = order.first else { return }
        replies = []
        owner = screen
        activity = .generating(first)
        job = Task {
            defer { finish() }
            for engine in order {
                guard !Task.isCancelled else { return }
                activity = .generating(engine)
                let tutor: any LocalTutor
                switch engine {
                case .apple: tutor = apple
                case .gemma: tutor = gemma
                }
                let started = ContinuousClock.now
                let result: Result<TutorResult, Error>
                do {
                    if let issue = issue(for: engine) { throw CoachError.unavailable(issue) }
                    result = .success(try await tutor.reply(to: task))
                } catch {
                    result = .failure(error)
                }
                let parts = started.duration(to: .now).components
                let elapsed = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
                inMemory = await gemma.isLoaded()
                guard !Task.isCancelled, owner == screen else { return }
                replies.append(CoachReply(id: engine, result: result, duration: elapsed))
            }
        }
    }

    func clear(for screen: UUID) {
        guard owner == screen else { return }
        if case .generating = activity { cancel() }
        owner = nil
        replies = []
    }

    func install() {
        guard !busy, !installed, canDownload else { return }
        let token = UUID()
        installation = token
        installMessage = "Preparing download…"
        fileError = nil
        activity = .installing
        job = Task {
            defer { finish() }
            do {
                try await files.install { [weak self] message in
                    Task { @MainActor [weak self] in
                        guard self?.installation == token, self?.activity == .installing else { return }
                        self?.installMessage = message
                    }
                }
            } catch {
                if !Task.isCancelled { fileError = error.localizedDescription }
            }
            refresh()
        }
    }

    func release(removeFiles: Bool = false) {
        guard !busy, inMemory || removeFiles else { return }
        fileError = nil
        activity = .releasing
        job = Task {
            defer { finish() }
            await gemma.unload()
            inMemory = false
            if removeFiles {
                do { try await files.remove() }
                catch { fileError = error.localizedDescription }
                refresh()
            }
        }
    }

    func cancel() {
        guard let job, activity != .releasing else { return }
        stopping = true
        job.cancel()
    }

    func interruptInference() {
        if case .generating = activity { cancel() }
    }

    private func finish() {
        let shouldUnload = stopping && inMemory
        job = nil
        activity = nil
        stopping = false
        if shouldUnload { release() }
    }
}
