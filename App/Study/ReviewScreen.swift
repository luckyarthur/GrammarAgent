import SwiftUI

struct ReviewScreen: View {
    @Environment(StudyStore.self) private var store
    @State private var showBookmarks = false
    @State private var round: PracticeRound?
    @State private var confirmReset = false

    private var cards: [StudyCard] { showBookmarks ? store.favorites : store.mistakes }

    var body: some View {
        Page {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                weeklyProgress(today: context.date)
            }
            Picker("Review list", selection: $showBookmarks) {
                Text("Missed · \(store.mistakes.count)").tag(false)
                Text("Saved · \(store.favorites.count)").tag(true)
            }.pickerStyle(.segmented)
            if cards.isEmpty {
                ContentUnavailableView(showBookmarks ? "No saved questions" : "No mistakes to revisit",
                    systemImage: showBookmarks ? "bookmark" : "checkmark.seal",
                    description: Text(showBookmarks ? "Use the bookmark during practice to save a question here." :
                                        "Any question you miss will stay here until you get it right."))
            } else {
                Button {
                    round = PracticeRound(title: showBookmarks ? "Saved questions" : "Missed questions",
                                          cards: cards.shuffled())
                } label: {
                    ActionLabel("Practice \(cards.count) \(cards.count == 1 ? "question" : "questions")")
                }.buttonStyle(.plain)
                ForEach(cards) { card in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(card.lesson).font(.subheadline.weight(.medium)).foregroundStyle(Palette.leaf)
                            Spacer()
                            let saved = store.progress.bookmarks.contains(card.id)
                            Button(saved ? "Remove bookmark" : "Save question",
                                   systemImage: saved ? "bookmark.fill" : "bookmark") {
                                store.bookmark(card)
                            }.labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                        }
                        Button {
                            round = PracticeRound(title: card.lesson, cards: [card])
                        } label: {
                            HStack {
                                Text(card.exercise.gap).inkTitle(.title3).multilineTextAlignment(.leading)
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(Palette.subdued)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }.panel()
                }
            }
        }
        .navigationTitle("Review")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Study options", systemImage: "ellipsis") {
                    Button("Reset study history", systemImage: "trash", role: .destructive) {
                        confirmReset = true
                    }
                }
                .confirmationDialog("Clear all progress, missed questions and bookmarks?",
                                    isPresented: $confirmReset, titleVisibility: .visible) {
                    Button("Reset study history", role: .destructive) { store.reset() }
                    Button("Cancel", role: .cancel) {}
                }
            }
        }
        .fullScreenCover(item: $round) { PracticeScreen(round: $0) }
    }

    private func weeklyProgress(today: Date) -> some View {
        let progress = store.progress
        let count = progress.daily[StudyProgress.dayKey(today), default: 0]
        return VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                metric("Today", "\(count)")
                metric("Attempts", "\(progress.attempts)")
                metric("Accuracy", progress.accuracy.map { "\($0)%" } ?? "–")
            }
            Divider()
            Text("Last seven days").eyebrow().foregroundStyle(Palette.subdued)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(-6...0, id: \.self) { offset in
                    if let date = Calendar.current.date(byAdding: .day, value: offset, to: today) {
                        let n = progress.daily[StudyProgress.dayKey(date), default: 0]
                        VStack(spacing: 7) {
                            ZStack(alignment: .bottom) {
                                Capsule().fill(Palette.soft).frame(width: 18, height: 52)
                                if n > 0 {
                                    Capsule().fill(Palette.leaf).frame(width: 18, height: CGFloat(min(n, 5)) * 10.4)
                                }
                            }
                            Text(date, format: .dateTime.weekday(.narrow))
                                .font(.caption.bold()).foregroundStyle(offset == 0 ? Palette.leaf : Palette.subdued)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(date.formatted(date: .abbreviated, time: .omitted)), \(n) attempts")
                    }
                }
            }
            Text("Aim for five answers a day. Every attempt counts, including retries.")
                .font(.footnote).foregroundStyle(Palette.subdued)
        }.panel()
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).inkTitle(.title2).monospacedDigit()
            Text(label).font(.caption.weight(.medium)).foregroundStyle(Palette.subdued)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
