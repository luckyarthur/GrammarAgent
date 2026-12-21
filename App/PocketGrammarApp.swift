import SwiftUI
import UIKit

@main
@MainActor
struct PocketGrammarApp: App {
    @State private var study = StudyStore()
    @State private var models = ModelCenter()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            TabView {
                Tab("Study", systemImage: "book.fill") {
                    NavigationStack { StudyHome() }
                }
                Tab("Coach", systemImage: "text.bubble.fill") {
                    NavigationStack { CoachScreen() }
                }
                Tab("Review", systemImage: "rectangle.stack.fill") {
                    NavigationStack { ReviewScreen() }
                }
                .badge(study.mistakes.count)
            }
            .environment(study)
            .environment(models)
            .tint(Palette.leaf)
            .onChange(of: phase) { _, newPhase in
                switch newPhase {
                case .active: models.refresh()
                case .inactive: models.interruptInference()
                case .background:
                    if models.busy { models.cancel() } else { models.release() }
                @unknown default: break
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
                if models.busy { models.interruptInference() } else { models.release() }
            }
        }
    }
}
