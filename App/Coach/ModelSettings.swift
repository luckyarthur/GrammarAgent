import SwiftUI

struct ModelSettings: View {
    @Environment(ModelCenter.self) private var center
    @Environment(\.dismiss) private var dismiss
    @State private var confirmRemoval = false
    @State private var confirmInstall = false

    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 12) {
                Label("Apple Foundation Models", systemImage: "apple.logo").font(.headline)
                status(center.appleIssue ?? "Available on this iPhone", ready: center.appleIssue == nil)
                Text("iOS manages this model. Pocket Grammar checks availability before every request.")
                    .font(.callout).foregroundStyle(Palette.subdued)
                Button("Refresh status", systemImage: "arrow.clockwise") { center.refresh() }
                    .disabled(center.busy)
            }.panel()
            VStack(alignment: .leading, spacing: 12) {
                Label("Gemma 3 · MLX", systemImage: "cpu").font(.headline)
                status(gemmaStatus, ready: center.installed)
                Text("A 1B-parameter, 4-bit English coach. The app downloads the model from Hugging Face once, then loads it from local storage.")
                    .font(.callout).foregroundStyle(Palette.subdued)
                if let url = URL(string: GemmaFiles.repository) {
                    Link("View model and license", destination: url).font(.callout)
                }
                modelActions
                if let error = center.fileError {
                    Text(error).font(.callout).foregroundStyle(Palette.terra)
                }
            }.panel()
            VStack(alignment: .leading, spacing: 8) {
                Label("Local study data", systemImage: "lock.fill").font(.headline)
                Text("Both coaches process your sentences locally. The app keeps your study counts, bookmarks and missed question IDs between sessions. Drafts and generated replies stay in memory.")
                Text("Release frees the loaded model. Remove deletes the downloaded files as well. Neither action erases study progress.")
            }.font(.callout).foregroundStyle(Palette.subdued)
        }
        .navigationTitle("Model settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { center.refresh() }
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        .alert("Download Gemma?", isPresented: $confirmInstall) {
            Button("Cancel", role: .cancel) {}
            Button("Download") { center.install() }
        } message: {
            Text("About 772 MB from Hugging Face. Wi-Fi is recommended. Keep the app open until setup finishes.")
        }
        .alert("Remove Gemma from this iPhone?", isPresented: $confirmRemoval) {
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) { center.release(removeFiles: true) }
        } message: {
            Text("You’ll need to download the model again to use the Gemma coach.")
        }
    }

    private var gemmaStatus: String {
        if !center.canDownload { return "A physical iPhone is required" }
        if center.inMemory { return "Loaded in memory" }
        return center.installed ? "Installed · Ready offline" : "Not downloaded"
    }

    @ViewBuilder
    private var modelActions: some View {
        if center.activity == .installing {
            HStack {
                ProgressView()
                Text(center.stopping ? "Stopping…" : center.installMessage).font(.callout)
            }
            Button("Cancel download", role: .cancel) { center.cancel() }.disabled(center.stopping)
        } else if center.activity == .releasing {
            ProgressView("Releasing model…")
        } else if center.installed {
            if center.inMemory {
                Button("Release from memory", systemImage: "memorychip") { center.release() }
                    .disabled(center.busy)
            }
            Button("Remove downloaded model", systemImage: "trash", role: .destructive) {
                confirmRemoval = true
            }.disabled(center.busy)
        } else if center.canDownload {
            Button { confirmInstall = true } label: {
                ActionLabel("Download · 772 MB", "arrow.down.circle")
            }
            .buttonStyle(.plain).disabled(center.busy)
        }
    }

    private func status(_ text: String, ready: Bool) -> some View {
        Label(text, systemImage: ready ? "checkmark.circle.fill" : "info.circle")
            .font(.callout.weight(.medium)).foregroundStyle(ready ? Palette.leaf : Palette.subdued)
    }
}
