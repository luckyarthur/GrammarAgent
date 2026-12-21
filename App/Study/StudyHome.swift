import SwiftUI

struct StudyHome: View {
    @Environment(StudyStore.self) private var store

    var body: some View {
        Page {
            if let lesson = store.next ?? store.lessons.first {
                NavigationLink {
                    LessonView(lesson: lesson)
                } label: {
                    LessonCover(lesson: lesson, complete: store.next == nil)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeading(title: "Your course", detail: "\(store.covered) of \(store.cards.count) tried")
                    ProgressView(value: Double(store.covered), total: Double(store.cards.count))
                        .tint(Palette.leaf).accessibilityLabel("Course progress")
                }
                VStack(spacing: 0) {
                    ForEach(store.lessons) { item in
                        NavigationLink {
                            LessonView(lesson: item)
                        } label: {
                            LessonRow(lesson: item, count: store.progress.count(in: item))
                        }
                        .buttonStyle(.plain)
                        if item.id != store.lessons.last?.id {
                            Divider().padding(.leading, 60)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 22))
            } else {
                ContentUnavailableView("Lessons unavailable", systemImage: "book.closed",
                    description: Text("The course file could not be read. You can still use Coach."))
            }
        }
        .navigationTitle("Pocket Grammar")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ModelSettingsButton() } }
    }
}

private struct LessonCover: View {
    let lesson: Lesson
    let complete: Bool
    @Environment(StudyStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize

    private var started: Bool { store.progress.count(in: lesson) > 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(complete ? "Practice again" : (started ? "In progress" : "Up next"))
                    .eyebrow().foregroundStyle(Palette.gold)
                Spacer()
                Text(lesson.level).font(.caption.bold())
                    .padding(.vertical, 5).padding(.horizontal, 10)
                    .background(.white.opacity(0.14), in: Capsule())
            }
            HStack(spacing: 4) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(lesson.title).inkTitle(.title)
                    Text("\(lesson.items.count) questions · 3 min")
                        .font(.subheadline).foregroundStyle(.white.opacity(0.87))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !typeSize.isAccessibilitySize {
                    Image("Book").resizable().scaledToFit()
                        .frame(maxWidth: 119, maxHeight: 124)
                        .accessibilityHidden(true)
                }
            }
            ActionLabel(complete ? "Revisit lesson" : (started ? "Continue lesson" : "Start lesson"),
                        gold: true)
        }
        .padding(21)
        .foregroundStyle(.white)
        .background {
            ZStack(alignment: .trailing) {
                LinearGradient(colors: [Palette.pine, Color(red: 0.08, green: 0.34, blue: 0.29)],
                               startPoint: .bottomLeading, endPoint: .topTrailing)
                ForEach(0..<4, id: \.self) { index in
                    Circle().stroke(.white.opacity(0.06), lineWidth: 1)
                        .frame(width: CGFloat(155 + index * 38))
                        .offset(x: CGFloat(40 + index * 19), y: -12)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
    }
}

private struct LessonRow: View {
    let lesson: Lesson
    let count: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 12) {
            if !typeSize.isAccessibilitySize {
                Image(systemName: lesson.icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(lesson.level == "A1" ? Palette.terra : Palette.leaf)
                    .frame(width: 46, height: 46)
                    .background(lesson.level == "A1" ? Palette.warm : Palette.soft,
                                in: RoundedRectangle(cornerRadius: 14))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(lesson.title).font(.headline)
                Text("\(lesson.level)  ·  \(count)/\(lesson.items.count) tried")
                    .font(.subheadline).foregroundStyle(Palette.subdued)
            }
            Spacer(minLength: 2)
            Image(systemName: count == lesson.items.count ? "checkmark.circle.fill" : "chevron.right")
                .foregroundStyle(count == lesson.items.count ? Palette.leaf : Palette.subdued)
                .font(.subheadline.weight(.semibold)).accessibilityHidden(true)
        }
        .padding(.vertical, 15)
        .contentShape(Rectangle())
    }
}

struct LessonView: View {
    let lesson: Lesson
    @Environment(StudyStore.self) private var store
    @State private var round: PracticeRound?

    private var remaining: [StudyCard] { store.progress.outstanding(in: lesson) }

    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 12) {
                Label("\(lesson.level)  ·  \(lesson.items.count) questions", systemImage: lesson.icon)
                    .eyebrow().foregroundStyle(Palette.leaf)
                Text(lesson.title).inkTitle(.largeTitle)
                Text(lesson.rule).font(.title3).lineSpacing(4)
            }
            RuleExample(quote: lesson.example, explanation: lesson.note)
            VStack(spacing: 10) {
                Button {
                    let deck = remaining.isEmpty ? lesson.cards : remaining
                    round = PracticeRound(title: lesson.title, cards: deck)
                } label: {
                    ActionLabel(startTitle)
                }
                .buttonStyle(.plain)
                if !remaining.isEmpty && remaining.count < lesson.items.count {
                    Button("Practice all \(lesson.items.count) questions") {
                        round = PracticeRound(title: lesson.title, cards: lesson.cards)
                    }
                    .frame(minHeight: 44)
                }
                Text("Try the sentence first. You can ask either coach for a second explanation after you answer.")
                    .font(.footnote).foregroundStyle(Palette.subdued).multilineTextAlignment(.center)
            }
        }
        .navigationTitle("Lesson")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $round) { item in
            PracticeScreen(round: item)
        }
    }

    private var startTitle: String {
        if remaining.isEmpty { return "Practice again" }
        if remaining.count == lesson.items.count { return "Start practice" }
        return "Continue · \(remaining.count) left"
    }
}
