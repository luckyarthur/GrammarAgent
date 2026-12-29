import SwiftUI

struct PracticeScreen: View {
    @Environment(StudyStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var round: PracticeRound
    @State private var input = ""
    @State private var showCoach = false
    @FocusState private var typing: Bool

    init(round: PracticeRound) {
        _round = State(initialValue: round)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let card = round.current {
                    ScrollViewReader { reader in
                        Page {
                            header(card)
                            prompt(card.exercise)
                            if let checked = round.checked {
                                feedback(checked).id("answer")
                            }
                        }
                        .onChange(of: round.answers.count) { _, _ in
                            guard round.checked != nil else { return }
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                                reader.scrollTo("answer", anchor: .top)
                            }
                        }
                        .safeAreaInset(edge: .bottom) { controls }
                    }
                    .id(card.id)
                } else {
                    summary
                }
            }
            .navigationTitle(round.current == nil ? "Results" : "Practice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly)
                }
                if let card = round.current {
                    ToolbarItem(placement: .topBarTrailing) {
                        let saved = store.progress.bookmarks.contains(card.id)
                        Button(saved ? "Remove bookmark" : "Save for review",
                               systemImage: saved ? "bookmark.fill" : "bookmark") {
                            store.bookmark(card)
                        }.labelStyle(.iconOnly)
                    }
                }
            }
            .sheet(isPresented: $showCoach) {
                if let answer = round.checked {
                    NavigationStack { CoachScreen(answer: answer) }
                }
            }
        }
        .tint(Palette.leaf)
    }

    private func header(_ card: StudyCard) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(card.lesson).font(.subheadline.weight(.medium))
                Spacer()
                Text("\(round.index + 1) / \(round.cards.count)").font(.subheadline.monospacedDigit())
            }
            .foregroundStyle(Palette.subdued)
            HStack(spacing: 4) {
                ForEach(round.cards.indices, id: \.self) { i in
                    Capsule().fill(mark(i)).frame(height: 6)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func mark(_ index: Int) -> Color {
        if round.answers.indices.contains(index) {
            return round.answers[index].correct ? Palette.leaf : Palette.terra
        }
        return index == round.index ? Palette.gold : Palette.line
    }

    @ViewBuilder
    private func prompt(_ item: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(item.typed ? "Fill the gap" : "Choose the best answer")
                .eyebrow().foregroundStyle(Palette.leaf)
            Text(item.gap).inkTitle(.title).lineSpacing(3)
                .accessibilityLabel(item.filling(" blank "))
            if let cue = item.cue {
                Text(cue).font(.subheadline).foregroundStyle(Palette.subdued)
                TextField("Your answer", text: $input, axis: .vertical)
                    .lineLimit(1...3).focused($typing).autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .padding(16)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16))
                    .overlay { RoundedRectangle(cornerRadius: 16).stroke(typing ? Palette.leaf : Palette.line) }
                    .disabled(round.checked != nil)
                    .onChange(of: input) { _, value in
                        if value.count > 60 { input = String(value.prefix(60)) }
                    }
            } else {
                ForEach(round.choices, id: \.self) { choice in
                    option(choice, item)
                }
            }
        }
    }

    private func option(_ choice: String, _ item: Exercise) -> some View {
        let selected = input == choice
        let checked = round.checked != nil
        let right = checked && item.accepts(choice)
        let wrong = checked && selected && !right
        let accent = wrong ? Palette.terra : Palette.leaf
        let icon = right ? "checkmark.circle.fill" : wrong ? "xmark.circle.fill"
            : selected ? "largecircle.fill.circle" : "circle"
        return Button {
            input = choice
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.title3)
                    .foregroundStyle(selected || right ? accent : Palette.subdued)
                Text(choice).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                Spacer()
            }
            .padding(16)
            .background(wrong ? Palette.warm : (right || selected ? Palette.soft : Palette.surface),
                        in: RoundedRectangle(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(selected || right ? accent : Palette.line, lineWidth: selected || right ? 2 : 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(checked)
        .accessibilityValue(right ? "Correct answer" : wrong ? "Incorrect choice" : selected ? "Selected" : "")
    }

    private func feedback(_ answer: Answer) -> some View {
        let right = answer.correct
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(right ? "That’s right" : "Here’s the answer",
                      systemImage: right ? "checkmark.seal.fill" : "lightbulb.fill")
                    .font(.headline).foregroundStyle(right ? Palette.leaf : Palette.terra)
                Spacer()
                ListenButton(text: answer.solution)
            }
            Text(answer.solution).inkTitle(.title2)
            Text(answer.card.exercise.reason).lineSpacing(3)
            if !right {
                Text("Added to Review. Get it right there to clear it.")
                    .font(.footnote).foregroundStyle(Palette.subdued)
            }
            Button { showCoach = true } label: {
                Label("Ask the coach", systemImage: "text.bubble.fill")
                    .font(.headline).frame(minHeight: 44)
            }.foregroundStyle(Palette.leaf)
        }.panel(right ? Palette.soft : Palette.warm)
    }

    private var controls: some View {
        Button {
            typing = false
            if round.checked != nil {
                input = ""
                round.advance()
            } else if let answer = round.submit(input) {
                store.record(answer)
            }
        } label: {
            ActionLabel(round.checked == nil ? "Check answer" :
                            (round.index + 1 == round.cards.count ? "See results" : "Next question"),
                        round.checked == nil ? "checkmark" : "arrow.right")
        }
        .buttonStyle(.plain)
        .disabled(round.checked == nil && input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    private var summary: some View {
        Page {
            VStack(spacing: 14) {
                Image("Book").resizable().scaledToFit().frame(height: 124).accessibilityHidden(true)
                Text(round.title).font(.headline).multilineTextAlignment(.center)
                Text("\(round.answers.count - round.missed.count) of \(round.cards.count) correct")
                    .inkTitle(.largeTitle).multilineTextAlignment(.center)
                Text(round.missed.isEmpty ? "Every answer was correct. Ready for another lesson?" :
                        "Try the missed questions again now or find them in Review.")
                    .multilineTextAlignment(.center).font(.callout)
            }.panel(Palette.soft)
            if !round.missed.isEmpty {
                Button {
                    round = PracticeRound(title: "Second try", cards: round.missed)
                } label: {
                    ActionLabel("Retry missed questions", "arrow.counterclockwise")
                }.buttonStyle(.plain)
            }
            Button { dismiss() } label: {
                ActionLabel("Done", "checkmark")
            }.buttonStyle(.plain)
            ForEach(round.answers, id: \.card.id) { answer in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: answer.correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(answer.correct ? Palette.leaf : Palette.terra)
                        .accessibilityLabel(answer.correct ? "Correct" : "Missed")
                    VStack(alignment: .leading, spacing: 5) {
                        Text(answer.solution).font(.body.weight(.medium))
                        if !answer.correct {
                            Text("Your answer: \(answer.response)").font(.subheadline)
                                .foregroundStyle(Palette.subdued)
                        }
                    }
                }
            }
        }
    }
}
