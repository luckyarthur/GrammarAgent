import SwiftUI

struct ModelSettings: View {
    @Environment(ModelCenter.self) private var center
    @Environment(\.dismiss) private var dismiss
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
                let issue = center.issue(for: .gemma)
                status(issue ?? (center.inMemory ? "Loaded in memory" : "Included in this app"),
                       ready: issue == nil)
                Text("Gemma runs on a physical iPhone. The app reads its weights from the bundle and checks them before first use.")
                    .font(.callout).foregroundStyle(Palette.subdued)
                Text("Using Gemma is subject to the Gemma Terms of Use and Prohibited Use Policy.")
                    .font(.footnote).foregroundStyle(Palette.subdued)
                NavigationLink("Model terms and open source licenses") {
                    BundledLicenses()
                }
                if let url = URL(string: GemmaFiles.repository) {
                    Link("View model source", destination: url).font(.callout)
                }
                if center.activity == .releasing {
                    ProgressView("Releasing model…")
                } else if center.inMemory {
                    Button("Release from memory", systemImage: "memorychip") { center.release() }
                        .disabled(center.busy)
                }
            }.panel()
            VStack(alignment: .leading, spacing: 8) {
                Label("Local study data", systemImage: "lock.fill").font(.headline)
                Text("Both coaches process your sentences locally. The app keeps your study counts, bookmarks and missed question IDs between sessions. Drafts and generated replies stay in memory.")
                Text("Releasing the model frees memory and keeps your study progress.")
            }.font(.callout).foregroundStyle(Palette.subdued)
        }
        .navigationTitle("Model settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { center.refresh() }
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }

    private func status(_ text: String, ready: Bool) -> some View {
        Label(text, systemImage: ready ? "checkmark.circle.fill" : "info.circle")
            .font(.callout.weight(.medium)).foregroundStyle(ready ? Palette.leaf : Palette.subdued)
    }
}

private struct BundledLicenses: View {
    private let documents = [
        ("Model license", "License.md"),
        ("Gemma notice", "Notice"),
        ("Gemma Terms of Use", "Terms.md"),
        ("Prohibited Use Policy", "Prohibited-Use.md"),
        ("Software notices", "ThirdPartyNotices.txt")
    ]

    var body: some View {
        List(documents, id: \.1) { title, name in
            NavigationLink(title) {
                ScrollView {
                    Text(verbatim: (try? String(contentsOf: GemmaFiles.directory.appending(path: name),
                                                encoding: .utf8)) ?? "Document unavailable.")
                        .font(.callout).textSelection(.enabled).padding()
                }
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
            }
        }.navigationTitle("Licenses")
    }
}
