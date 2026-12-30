import Foundation

enum Engine: String, CaseIterable, Identifiable, Sendable {
    case apple, gemma
    var id: String { rawValue }
    var name: String { self == .apple ? "Apple" : "Gemma" }
    var title: String { self == .apple ? "Apple Foundation Models" : "Gemma 3 · MLX" }
    var symbol: String { self == .apple ? "apple.logo" : "cpu" }
}

enum CoachSelection: String, CaseIterable, Identifiable {
    case apple = "Apple"
    case gemma = "Gemma"
    case compare = "Both"
    var id: String { rawValue }
    static func initial(saved: String?, appleAvailable: Bool, gemmaAvailable: Bool) -> Self {
        if let saved, let preference = Self(rawValue: saved) { return preference }
        return !appleAvailable && gemmaAvailable ? .gemma : .apple
    }

    var engines: [Engine] {
        switch self {
        case .apple: return [.apple]
        case .gemma: return [.gemma]
        case .compare: return [.apple, .gemma]
        }
    }
}

protocol LocalTutor: Sendable {
    func reply(to task: TutorTask) async throws -> TutorResult
}
