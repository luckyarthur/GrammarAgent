import SwiftUI
import UIKit
import FoundationModels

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
            .onChange(of: SystemLanguageModel.default.availability) { _, _ in
                models.refresh()
            }
            .onChange(of: phase) { _, newPhase in
                switch newPhase {
                case .active: models.refresh()
                case .inactive, .background: models.cancel()
                @unknown default: break
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
                models.cancel()
            }
        }
    }
}
