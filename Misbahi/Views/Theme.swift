import Observation
import SwiftUI
import UIKit

/// A complete set of colours. Add a new one to `all` and it appears in Settings by itself.
struct Palette: Identifiable, Equatable {
    var displayName: String {
        switch id {
        case "rose": return L(name, "Rose")
        case "roseNight": return L(name, "Rose night")
        case "emerald": return L(name, "Green and antique gold")
        case "turquoise": return L(name, "Turquoise")
        default: return name
        }
    }

    let id: String
    let name: String
    let isLight: Bool
    let ground: Color
    let ground2: Color
    let surface: Color
    let line: Color
    let ink: Color
    let soft: Color
    let bead: Color
    let beadHi: Color
    let beadOff: Color
    let onBead: Color
    let accent: Color
    let accentInk: Color
    let tassel: Color

    static let all: [Palette] = [
        Palette(id: "rose", name: "وردي", isLight: true,
                ground: Color(hex: 0xFFEAF0), ground2: Color(hex: 0xF6BFCF), surface: Color(hex: 0xFFF6F8), line: Color(hex: 0xE5A5B8), ink: Color(hex: 0x4A0F29), soft: Color(hex: 0x7D2D4A), bead: Color(hex: 0xC93E6E), beadHi: Color(hex: 0xF9B3C8), beadOff: Color(hex: 0xEFAFC1), onBead: Color(hex: 0xFFFFFF), accent: Color(hex: 0xA01B4E), accentInk: Color(hex: 0xFFFFFF), tassel: Color(hex: 0xB4853A)),
        Palette(id: "roseNight", name: "وردي ليلي", isLight: false,
                ground: Color(hex: 0x43112A), ground2: Color(hex: 0x220614), surface: Color(hex: 0x57203A), line: Color(hex: 0x7D3B57), ink: Color(hex: 0xFFFFFF), soft: Color(hex: 0xEDBFCD), bead: Color(hex: 0xF08FAE), beadHi: Color(hex: 0xFFD6E1), beadOff: Color(hex: 0x6B2A47), onBead: Color(hex: 0x3A0A20), accent: Color(hex: 0xD9B26A), accentInk: Color(hex: 0x2C1703), tassel: Color(hex: 0xD9B26A)),
        Palette(id: "emerald", name: "أخضر وذهبي معتق", isLight: false,
                ground: Color(hex: 0x0F3D2E), ground2: Color(hex: 0x061F17), surface: Color(hex: 0x174C3A), line: Color(hex: 0x3C6B54), ink: Color(hex: 0xFFF8E7), soft: Color(hex: 0xCFD8BE), bead: Color(hex: 0xC29B52), beadHi: Color(hex: 0xF1DDA8), beadOff: Color(hex: 0x265642), onBead: Color(hex: 0x231800), accent: Color(hex: 0xDDBB72), accentInk: Color(hex: 0x261900), tassel: Color(hex: 0xE3C684)),
        Palette(id: "turquoise", name: "فيروزي", isLight: false,
                ground: Color(hex: 0x0B333B), ground2: Color(hex: 0x072329), surface: Color(hex: 0x114650), line: Color(hex: 0x2A6570), ink: Color(hex: 0xFFFFFF), soft: Color(hex: 0xB4D5D6), bead: Color(hex: 0x45C4B8), beadHi: Color(hex: 0xB4F0E9), beadOff: Color(hex: 0x1A5D69), onBead: Color(hex: 0x04262A), accent: Color(hex: 0xFF7350), accentInk: Color(hex: 0x2A0A02), tassel: Color(hex: 0xFF7350))
    ]
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1)
    }
}

@MainActor
@Observable
final class ThemeStore {
    static let shared = ThemeStore()
    private(set) var palette: Palette

    private init() {
        let saved = UserDefaults.standard.string(forKey: "palette")
        palette = Palette.all.first { $0.id == saved } ?? Palette.all[0]
    }

    func choose(_ new: Palette) {
        palette = new
        UserDefaults.standard.set(new.id, forKey: "palette")
    }
}

/// The current colours. Views that read these update when the palette changes.
@MainActor
enum Theme {
    static var palette: Palette { ThemeStore.shared.palette }
    static var ground: Color { palette.ground }
    static var surface: Color { palette.surface }
    static var line: Color { palette.line }
    static var ink: Color { palette.ink }
    static var soft: Color { palette.soft }
    static var bead: Color { palette.bead }
    static var beadHi: Color { palette.beadHi }
    static var beadOff: Color { palette.beadOff }
    static var onBead: Color { palette.onBead }
    static var accent: Color { palette.accent }
    static var accentInk: Color { palette.accentInk }
    static var tassel: Color { palette.tassel }
    static var backdrop: LinearGradient {
        LinearGradient(colors: [palette.ground, palette.ground2], startPoint: .top, endPoint: .bottom)
    }

    /// Naskh lettering for Arabic dhikr. Amiri ships inside the app, so it looks the same on every phone.
    static func naskh(_ size: CGFloat, relativeTo style: Font.TextStyle = .title2) -> Font {
        .custom(size >= 30 ? "Amiri-Bold" : "Amiri-Regular", size: size, relativeTo: style)
    }

    /// For verses. The phone's own fonts lack some Quranic marks and break words around them.
    static func quran(_ size: CGFloat, relativeTo style: Font.TextStyle = .title2) -> Font {
        .custom("AmiriQuran-Regular", size: size, relativeTo: style)
    }

    /// For interface text that changes with the language: naskh in Arabic, the system font in English.
    static func heading(_ size: CGFloat, relativeTo style: Font.TextStyle = .title2) -> Font {
        LanguageStore.shared.isEnglish ? .system(size: size * 0.8, weight: .semibold, design: .rounded) : naskh(size, relativeTo: style)
    }
}

struct FilledButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Look(configuration: configuration) }

    private struct Look: View {
        let configuration: ButtonStyleConfiguration
        var body: some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.accentInk)
            .padding(.horizontal, 26)
            .frame(minHeight: 50)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.75 : 1), in: Capsule())
        }
    }
}

struct OutlineButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Look(configuration: configuration) }

    private struct Look: View {
        let configuration: ButtonStyleConfiguration
        var body: some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 18)
            .frame(minHeight: 46)
            .background(configuration.isPressed ? Theme.line : .clear, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1.5))
        }
    }
}

/// The opening words, in Quranic lettering.
struct OpeningWords: View {
    var body: some View {
        VStack(spacing: 6) {
            Text("بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ")
                .font(Theme.quran(32, relativeTo: .largeTitle))
                .foregroundStyle(Theme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.vertical, 8)
            if LanguageStore.shared.isEnglish {
                Text("In the name of Allah, the Most Compassionate, the Most Merciful").font(.footnote).foregroundStyle(Theme.soft)
            }
            Text(L("تقبّل الله صالح الأعمال", "May Allah accept our good deeds"))
                .font(Theme.heading(21))
                .foregroundStyle(Theme.soft)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Colour choices as small bead previews.
struct PalettePicker: View {
    var body: some View {
        let current = Theme.palette
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 12)], spacing: 12) {
            ForEach(Palette.all) { palette in
                Button { ThemeStore.shared.choose(palette) } label: {
                    VStack(spacing: 10) {
                        HStack(spacing: -3) {
                            ForEach(0..<4, id: \.self) { _ in
                                Circle().fill(RadialGradient(colors: [palette.beadHi, palette.bead], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 14))
                                    .frame(width: 20, height: 20)
                            }
                            Capsule().fill(palette.tassel).frame(width: 14, height: 24).padding(.leading, 5)
                        }
                        Text(palette.displayName).multilineTextAlignment(.center).font(.footnote.weight(.medium)).foregroundStyle(palette.ink)
                    }
                    .frame(maxWidth: .infinity, minHeight: 84)
                    .background(LinearGradient(colors: [palette.ground, palette.ground2], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(current == palette ? current.accent : palette.line, lineWidth: current == palette ? 3 : 1))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(current == palette ? .isSelected : [])
            }
        }
    }
}

/// Arabic or English, each named in its own language.
struct LanguagePicker: View {
    var body: some View {
        Picker(L("اللغة", "Language"), selection: Binding(
            get: { LanguageStore.shared.isEnglish },
            set: { LanguageStore.shared.choose(english: $0) }
        )) {
            Text("العربية").tag(false)
            Text("English").tag(true)
        }
        .pickerStyle(.segmented)
    }
}

/// Pronunciation and meaning under an Arabic dhikr. Shows nothing in Arabic.
struct GlossText: View {
    let text: String
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        if let gloss = Gloss.of(text) {
            VStack(alignment: alignment, spacing: 2) {
                Text(gloss.sound).font(.subheadline.weight(.medium)).foregroundStyle(Theme.ink)
                Text(gloss.meaning).font(.footnote).foregroundStyle(Theme.soft)
            }
            .multilineTextAlignment(alignment == .center ? .center : .leading)
        }
    }
}

extension View {
    /// Language, direction and colours. Sheets and full-screen covers take their direction from the
    /// phone, not from the screen that opened them, so each one needs this too.
    func appStyle() -> some View { modifier(AppStyle()) }
}

private struct AppStyle: ViewModifier {
    func body(content: Content) -> some View {
        let isEnglish = LanguageStore.shared.isEnglish
        content
            .environment(\.layoutDirection, isEnglish ? .leftToRight : .rightToLeft)
            .environment(\.locale, LanguageStore.shared.locale)
            .preferredColorScheme(Theme.palette.isLight ? .light : .dark)
            .tint(Theme.accent)
            .onAppear { Self.apply(isEnglish) }
            .onChange(of: isEnglish) { _, new in Self.apply(new) }
    }

    /// Navigation bars, swipe actions and the back gesture belong to UIKit and follow the window.
    private static func apply(_ isEnglish: Bool) {
        let direction: UITraitEnvironmentLayoutDirection = isEnglish ? .leftToRight : .rightToLeft
        var turned = false
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            if scene.traitCollection.layoutDirection != direction { turned = true }
            scene.traitOverrides.layoutDirection = direction
        }
        // After the window has passed the new direction on to everything in it.
        if turned { DispatchQueue.main.async { LanguageStore.shared.windowTurned() } }
    }
}
