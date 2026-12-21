import SwiftUI

struct CoachScreen: View {
    var answer: Answer? = nil
    @Environment(ModelCenter.self) private var center
    @Environment(\.dismiss) private var dismiss
    @State private var screen = UUID()
    @State private var draft = ""
    @State private var showSettings = false
    @FocusState private var editing: Bool

    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var writing: Bool { answer == nil }
    private var ready: Bool { center.selection.engines.contains { center.issue(for: $0) == nil } }
    private var validInput: Bool { !writing || (!trimmed.isEmpty && draft.count <= TutorTask.limit) }

    var body: some View {
        @Bindable var center = center
        ScrollViewReader { proxy in
            Page {
                if let answer {
                    reference(answer)
                } else {
                    editor
                }
                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        Text("On this iPhone").eyebrow().foregroundStyle(Palette.leaf)
                        Spacer()
                        Button("Model settings") { showSettings = true }.font(.subheadline.weight(.medium))
                    }
                    Picker("Local model", selection: $center.selection) {
                        ForEach(CoachSelection.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented).disabled(center.busy)
                    .onChange(of: center.selection) { _, _ in center.clear(for: screen) }
                    if center.selection == .compare {
                        Text("Apple goes first, then Gemma. Each model sees the same exercise or sentence.")
                            .font(.footnote).foregroundStyle(Palette.subdued)
                    }
                    ForEach(center.selection.engines) { engine in
                        if let hint = center.issue(for: engine), center.owner != screen {
                            Label("\(engine.name) · \(hint)", systemImage: "info.circle")
                                .font(.footnote).foregroundStyle(Palette.subdued)
                        }
                    }
                }
                actions
                if center.owner == screen {
                    ForEach(center.replies) { item in
                        reply(item)
                    }
                    if case .generating(let engine) = center.activity {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text(center.stopping ? "Stopping…" : status(for: engine))
                                .font(.callout).foregroundStyle(Palette.subdued)
                        }.panel()
                    }
                }
                Text("The coaches can make mistakes. Check their suggestions against the lesson. Your text stays on this iPhone.")
                    .font(.footnote).foregroundStyle(Palette.subdued)
            }
            .onChange(of: center.replies.count) { _, count in
                if count == 1, center.owner == screen { proxy.scrollTo("action", anchor: .top) }
            }
        }
        .navigationTitle(writing ? "Writing coach" : "Ask the coach")
        .navigationBarTitleDisplayMode(writing ? .large : .inline)
        .onAppear { center.refresh() }
        .onDisappear { center.clear(for: screen) }
        .sheet(isPresented: $showSettings) { NavigationStack { ModelSettings() } }
        .toolbar {
            if !writing {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            if editing {
                ToolbarItem(placement: .keyboard) {
                    Button("Done") { editing = false }.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Your sentence").eyebrow().foregroundStyle(Palette.leaf)
                Spacer()
                if !draft.isEmpty {
                    Button("Clear") { draft = "" }.disabled(center.busy)
                }
            }
            TextField("Write a sentence in English…", text: $draft, axis: .vertical)
                .lineLimit(4...9).font(.title3).focused($editing)
                .disabled(center.busy).autocorrectionDisabled()
                .onChange(of: draft) { _, _ in center.clear(for: screen) }
            HStack {
                Button("Try an example", systemImage: "lightbulb") {
                    draft = "I have sent the new build yesterday."
                    editing = false
                }
                .font(.subheadline.weight(.semibold)).disabled(center.busy)
                Spacer()
                Text("\(draft.count)/\(TutorTask.limit)").font(.footnote.monospacedDigit())
                    .foregroundStyle(draft.count > TutorTask.limit ? Palette.terra : Palette.subdued)
            }
        }.panel()
    }

    private func reference(_ answer: Answer) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Answer key").eyebrow().foregroundStyle(Palette.leaf)
            Text(answer.solution).inkTitle(.title2)
            Text("Your answer: \(answer.response)").font(.callout)
            Text(answer.card.exercise.reason).foregroundStyle(Palette.subdued)
        }.panel(Palette.soft)
    }

    @ViewBuilder
    private var actions: some View {
        Group {
            if case .generating = center.activity, center.owner == screen {
                Button { center.cancel() } label: {
                    ActionLabel(center.stopping ? "Stopping…" : "Stop", "stop.fill")
                }
                .disabled(center.stopping)
            } else if center.activity == .installing {
                Button { showSettings = true } label: { ActionLabel("View download", "arrow.down.circle") }
            } else if !ready {
                Button { showSettings = true } label: { ActionLabel("Set up a model", "slider.horizontal.3") }
            } else {
                Button {
                    editing = false
                    let request = answer.map { TutorTask.explain($0) } ?? .revise(trimmed)
                    center.generate(request, for: screen)
                } label: {
                    ActionLabel(writing ? "Check my sentence" : "Explain this answer", "text.bubble.fill")
                }
                .disabled(!validInput || center.busy)
            }
        }
        .buttonStyle(.plain).id("action")
    }

    private func status(for engine: Engine) -> String {
        if engine == .gemma && !center.inMemory { return "Loading Gemma and preparing feedback…" }
        return "\(engine.name) is preparing feedback…"
    }

    private func reply(_ item: CoachReply) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .firstTextBaseline) {
                Label(item.id.title, systemImage: item.id.symbol).font(.headline)
                Spacer()
                if case .success = item.result {
                    Text("\(item.duration, format: .number.precision(.fractionLength(1))) s")
                        .font(.footnote.monospacedDigit())
                }
            }.foregroundStyle(Palette.leaf)
            Divider()
            switch item.result {
            case .success(.formatted(let note)):
                if writing {
                    HStack(alignment: .top) {
                        Text(verbatim: note.correction).inkTitle(.title2)
                        Spacer()
                        ListenButton(text: note.correction)
                    }
                }
                Text("Why").eyebrow().foregroundStyle(Palette.subdued)
                Text(verbatim: note.why).lineSpacing(3)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Another example").eyebrow().foregroundStyle(Palette.leaf)
                    Text(verbatim: note.example).font(.body.italic())
                }.panel(Palette.soft, inset: 14)
            case .success(.unstructured(let raw)):
                Text("Free-form reply").eyebrow().foregroundStyle(Palette.subdued)
                Text(verbatim: raw)
            case .failure(let error):
                Label(error.localizedDescription, systemImage: "exclamationmark.circle")
                    .foregroundStyle(Palette.terra)
                Button("Check model settings") { showSettings = true }
            }
        }.textSelection(.enabled).panel()
    }
}
