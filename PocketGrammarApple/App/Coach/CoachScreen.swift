import SwiftUI
import UIKit

struct CoachScreen: View {
    var answer: Answer? = nil
    @Environment(ModelCenter.self) private var center
    @Environment(\.dismiss) private var dismiss
    @State private var screen = UUID()
    @State private var draft = ""
    @State private var showSettings = false
    @State private var reviewText: ReviewText?
    @FocusState private var editing: Bool

    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var writing: Bool { answer == nil }
    private var ready: Bool { center.access.canGenerate }
    private var validInput: Bool { !writing || (!trimmed.isEmpty && draft.count <= TutorTask.limit) }

    var body: some View {
        ScrollViewReader { proxy in
            Page {
                if let answer {
                    reference(answer)
                } else {
                    editor
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Apple Foundation Models", systemImage: "apple.logo")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Button { showSettings = true } label: {
                            Image(systemName: "info.circle").frame(width: 40, height: 40)
                        }.accessibilityLabel("Model status")
                    }
                    if let hint = center.appleIssue {
                        Text(hint).font(.callout).foregroundStyle(Palette.subdued)
                    }
                }
                actions
                if writing && center.access.offerWritingTools {
                    Text("Choose Proofread (校对) in the system editor. You decide which changes to keep. Optional extensions use your iOS privacy settings.")
                        .font(.footnote).foregroundStyle(Palette.subdued)
                }
                if center.owner == screen {
                    if let item = center.reply {
                        reply(item)
                    } else if center.busy {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text(center.stopping ? "Stopping…" : "Preparing feedback…")
                                .font(.callout).foregroundStyle(Palette.subdued)
                        }.panel()
                    }
                }
                Text("The coach can make mistakes. Check its suggestions against the lesson.")
                    .font(.footnote).foregroundStyle(Palette.subdued)
            }
            .onChange(of: center.reply?.id) { _, id in
                if id != nil, center.owner == screen { proxy.scrollTo("action", anchor: .top) }
            }
        }
        .navigationTitle(writing ? "Writing coach" : "Ask the coach")
        .navigationBarTitleDisplayMode(writing ? .large : .inline)
        .onAppear { center.refresh() }
        .onDisappear { center.clear(for: screen) }
        .sheet(isPresented: $showSettings) { NavigationStack { ModelSettings() } }
        .sheet(item: $reviewText) { item in
            WritingReview(text: item.text) { result in
                if let result { draft = result }
                reviewText = nil
                center.refresh()
            }
        }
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
            if center.busy, center.owner == screen {
                Button { center.cancel() } label: {
                    ActionLabel(center.stopping ? "Stopping…" : "Stop", "stop.fill")
                }
                .disabled(center.stopping)
            } else if !ready {
                if writing && center.access.offerWritingTools {
                    Button {
                        editing = false
                        reviewText = ReviewText(text: draft)
                    } label: {
                        ActionLabel("Open Writing Tools", "pencil.and.scribble")
                    }
                    .disabled(!validInput || center.busy)
                } else {
                    Button { showSettings = true } label: { ActionLabel("Check model status", "info.circle") }
                }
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

    private func reply(_ item: CoachReply) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .firstTextBaseline) {
                Label("Apple Foundation Models", systemImage: "apple.logo").font(.headline)
                Spacer()
                if case .success = item.result {
                    Text("\(item.duration, format: .number.precision(.fractionLength(1))) s")
                        .font(.footnote.monospacedDigit())
                }
            }.foregroundStyle(Palette.leaf)
            Divider()
            switch item.result {
            case .success(let note):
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
            case .failure(let error):
                Label(error.localizedDescription, systemImage: "exclamationmark.circle")
                    .foregroundStyle(Palette.terra)
                Button("Check model status") { showSettings = true }
            }
        }.textSelection(.enabled).panel()
    }
}

private struct ReviewText: Identifiable {
    let id = UUID()
    let text: String
}

/// A user-initiated system editor. Its edits never become a generated CoachReply.
private struct WritingReview: UIViewControllerRepresentable {
    let text: String
    let finish: (String?) -> Void

    func makeUIViewController(context: Context) -> UINavigationController {
        UINavigationController(rootViewController: Editor(text: text, finish: finish))
    }

    func updateUIViewController(_ controller: UINavigationController, context: Context) {}

    final class Editor: UIViewController {
        private let input = UITextView()
        private let hint = UILabel()
        private let finish: (String?) -> Void
        private var opened = false

        init(text: String, finish: @escaping (String?) -> Void) {
            self.finish = finish
            super.init(nibName: nil, bundle: nil)
            input.text = text
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        override func viewDidLoad() {
            super.viewDidLoad()
            title = "Writing Tools"
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                systemItem: .cancel, primaryAction: UIAction { [weak self] _ in self?.finish(nil) }
            )
            navigationItem.rightBarButtonItem = UIBarButtonItem(
                title: "Use text", primaryAction: UIAction { [weak self] _ in self?.applyText() }
            )
            view.backgroundColor = .systemBackground
            input.font = .preferredFont(forTextStyle: .title3)
            input.adjustsFontForContentSizeCategory = true
            input.writingToolsBehavior = .complete
            input.autocorrectionType = .no
            input.accessibilityLabel = "Sentence to proofread"
            hint.text = "Choose Proofread (校对), review the edits, then tap Use text."
            hint.font = .preferredFont(forTextStyle: .callout)
            hint.adjustsFontForContentSizeCategory = true
            hint.textColor = .secondaryLabel
            hint.numberOfLines = 0
            hint.setContentCompressionResistancePriority(.required, for: .vertical)
            let retry = UIButton(configuration: .tinted(), primaryAction: UIAction(
                title: "Open Writing Tools", image: UIImage(systemName: "pencil.and.scribble")
            ) { [weak self] _ in self?.openTools() })
            let stack = UIStackView(arrangedSubviews: [hint, input, retry])
            stack.axis = .vertical
            stack.spacing = 12
            stack.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(stack)
            let margins = view.layoutMarginsGuide
            NSLayoutConstraint.activate([
                stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
                stack.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
                stack.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -12)
            ])
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard !opened else { return }
            opened = true
            openTools()
        }

        private func openTools() {
            guard !input.isWritingToolsActive else { return }
            guard !input.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                hint.text = "Enter a sentence first."
                return
            }
            input.becomeFirstResponder()
            input.selectedRange = NSRange(location: 0, length: input.text.utf16.count)
            DispatchQueue.main.async { [weak self] in
                guard let self, input.window != nil, !input.isWritingToolsActive else { return }
                let action = #selector(UIResponderStandardEditActions.showWritingTools(_:))
                guard input.canPerformAction(action, withSender: self),
                      UIApplication.shared.sendAction(action, to: input, from: self, for: nil) else {
                    hint.text = "Tap the selection and look for Writing Tools (写作工具). If it is missing, this system editor cannot offer proofreading right now."
                    return
                }
                hint.text = "Choose Proofread (校对), review the edits, then tap Use text."
            }
        }

        private func applyText() {
            guard !input.isWritingToolsActive else {
                hint.text = "Finish the system review before saving your text."
                return
            }
            finish(input.text)
        }
    }
}
