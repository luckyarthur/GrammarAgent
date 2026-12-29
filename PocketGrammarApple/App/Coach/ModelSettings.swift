import FoundationModels
import SwiftUI

struct ModelSettings: View {
    @Environment(ModelCenter.self) private var center
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scene
    @State private var testID: UUID?
    @State private var testResult: String?

    private var model: CoachAccess.Model { center.access.model }

    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 12) {
                Label("Apple Foundation Models", systemImage: "apple.logo").font(.headline)
                if let issue = model.explanation {
                    Label(model == .modelNotReady ? "Preparing" : "Unavailable", systemImage: "info.circle")
                        .foregroundStyle(Palette.terra).bold()
                    Text(issue)
                    if model == .deviceNotEligible {
                        Text("Check storage and make sure your device and Siri use the same supported language. Apple also checks regional eligibility.")
                            .font(.callout).foregroundStyle(Palette.subdued)
                    }
                } else {
                    Label("Available", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Palette.leaf).bold()
                }
                Divider()
                LabeledContent("System result") {
                    Text(verbatim: model.code).font(.callout.monospaced())
                        .multilineTextAlignment(.trailing).textSelection(.enabled)
                }
                LabeledContent("Last checked") {
                    Text(center.checkedAt, format: .dateTime.hour().minute().second())
                }
                Button("Refresh status", systemImage: "arrow.clockwise") { center.refresh() }
                    .disabled(center.busy || testID != nil)
            }.panel()

            if center.access.canGenerate {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Test the coach", systemImage: "checkmark.bubble").font(.headline)
                    Text("Use the on-device model to correct “She walk to work every day.”")
                    if testID != nil {
                        ProgressView("Checking the example…")
                    } else {
                        Button("Run model test") {
                            center.refresh()
                            guard center.access.canGenerate else { return }
                            testResult = nil
                            testID = UUID()
                        }.disabled(center.busy)
                    }
                    if let testResult { Text(testResult).textSelection(.enabled) }
                }.panel()
            }

            VStack(alignment: .leading, spacing: 10) {
                Label("Writing Tools", systemImage: "pencil.and.scribble").font(.headline)
                if center.access.writingToolsSupported {
                    Text("iOS reports support for Writing Tools. You may still need to enable them in Settings.")
                    if center.access.offerWritingTools {
                        Text("In Coach, enter a sentence and tap Open Writing Tools. Choose Proofread (校对) in the system menu.")
                    }
                } else {
                    Text("The system currently reports no Writing Tools support.")
                }
                Text("Writing Tools use your system settings. Optional extensions have their own privacy terms. Pocket Grammar never calls those services directly.")
                    .font(.footnote).foregroundStyle(Palette.subdued)
            }.panel()
            #if targetEnvironment(simulator)
            Label("Simulator checks the host Mac’s model.", systemImage: "desktopcomputer")
                .font(.callout).foregroundStyle(Palette.subdued)
            #endif
        }
        .navigationTitle("Model status")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { center.refresh() }
        .onChange(of: model) { _, _ in testID = nil; testResult = nil }
        .onChange(of: scene) { _, next in if next != .active { testID = nil } }
        .task(id: testID) {
            guard let id = testID else { return }
            defer { if id == testID { testID = nil } }
            do {
                let note = try await AppleTutor().reply(to: .revise("She walk to work every day."))
                guard !Task.isCancelled, id == testID else { return }
                testResult = "Model replied\n" + note.correction
            } catch {
                guard !Task.isCancelled, id == testID else { return }
                testResult = error.localizedDescription
            }
            center.refresh()
        }
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
}
