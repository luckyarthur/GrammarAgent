import SwiftUI
import AVFoundation

enum Palette {
    static let paper = adaptive(0xF8F7F1, 0x101D1B)
    static let surface = adaptive(0xFFFFFF, 0x192D29)
    static let ink = adaptive(0x16352F, 0xF5F4EC)
    static let subdued = adaptive(0x506760, 0xB6CBC4)
    static let leaf = adaptive(0x12644F, 0x88E1B4)
    static let soft = adaptive(0xE1F0E6, 0x24473B)
    static let terra = adaptive(0xA54224, 0xFFB498)
    static let warm = adaptive(0xFDEADD, 0x4C322A)
    static let line = adaptive(0xDBE5DE, 0x365049)
    static let gold = Color(red: 1, green: 0.84, blue: 0.45)
    static let pine = Color(red: 0.045, green: 0.232, blue: 0.197)

    private static func adaptive(_ day: UInt32, _ night: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? night : day
            return UIColor(red: CGFloat((value >> 16) & 255) / 255,
                           green: CGFloat((value >> 8) & 255) / 255,
                           blue: CGFloat(value & 255) / 255, alpha: 1)
        })
    }
}

struct Page<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) { content() }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .foregroundStyle(Palette.ink)
        .background(Palette.paper.ignoresSafeArea())
    }
}

extension View {
    func panel(_ background: Color = Palette.surface, inset: CGFloat = 18) -> some View {
        self.padding(inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    func inkTitle(_ size: Font.TextStyle = .title) -> some View {
        self.font(.system(size, design: .serif, weight: .semibold))
            .fixedSize(horizontal: false, vertical: true)
    }

    func eyebrow() -> some View {
        self.font(.caption.weight(.bold)).tracking(1.25).textCase(.uppercase)
    }
}

struct ActionLabel: View {
    let title: String
    let symbol: String
    var gold = false
    @Environment(\.isEnabled) private var enabled

    init(_ title: String, _ symbol: String = "arrow.right", gold: Bool = false) {
        self.title = title
        self.symbol = symbol
        self.gold = gold
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(title).multilineTextAlignment(.center)
            Image(systemName: symbol).accessibilityHidden(true)
        }
        .font(.headline)
        .foregroundStyle(gold ? Palette.pine : Palette.paper)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(gold ? Palette.gold : Palette.leaf, in: Capsule())
        .opacity(enabled ? 1 : 0.46)
        .contentShape(Capsule())
    }
}

struct RuleExample: View {
    let quote: String
    let explanation: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Example").eyebrow().foregroundStyle(Palette.leaf)
                Spacer()
                ListenButton(text: quote)
            }
            Text(verbatim: quote).inkTitle(.title2)
            Text(verbatim: explanation).font(.body).foregroundStyle(Palette.subdued)
        }.panel(Palette.soft)
    }
}

struct ListenButton: View {
    let text: String
    @State private var voice = AVSpeechSynthesizer()

    var body: some View {
        Button {
            if voice.isSpeaking {
                voice.stopSpeaking(at: .immediate)
            } else {
                let speech = AVSpeechUtterance(string: text)
                speech.voice = AVSpeechSynthesisVoice(language: "en-US")
                speech.rate = 0.46
                voice.speak(speech)
            }
        } label: {
            Image(systemName: "speaker.wave.2.fill").frame(width: 44, height: 44)
                .background(Palette.leaf.opacity(0.1), in: Circle())
        }
        .foregroundStyle(Palette.leaf)
        .accessibilityLabel("Play or stop this sentence")
        .onDisappear { voice.stopSpeaking(at: .immediate) }
    }
}

struct SectionHeading: View {
    let title: String
    var detail: String = ""

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).inkTitle(.title2)
            Spacer()
            if !detail.isEmpty {
                Text(detail).font(.subheadline.weight(.medium)).foregroundStyle(Palette.subdued)
            }
        }
    }
}

struct ModelSettingsButton: View {
    @State private var showing = false
    var body: some View {
        Button("Model settings", systemImage: "slider.horizontal.3") { showing = true }
            .labelStyle(.iconOnly)
            .sheet(isPresented: $showing) {
                NavigationStack { ModelSettings() }
            }
    }
}
