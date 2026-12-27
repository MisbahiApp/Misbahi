import Foundation
import Observation

/// The app speaks Arabic or English. The choice is made inside the app, because many people
/// here keep their phone in English and still want this app in Arabic.
@Observable
final class LanguageStore: @unchecked Sendable {
    static let shared = LanguageStore()
    static let key = "language"

    private(set) var isEnglish: Bool
    /// Goes up once the window has really turned round, so lists can be built again the right way.
    private(set) var turns = 0
    /// Identity for lists and scrolling views. Rows built for one direction show mirrored,
    /// like a reflection, if the direction changes underneath them.
    var layoutID: String { "\(isEnglish)-\(turns)" }

    private init() {
        switch UserDefaults.standard.string(forKey: Self.key) {
        case "en": isEnglish = true
        case "ar": isEnglish = false
        // First launch: Arabic if it is anywhere among the phone's languages.
        default: isEnglish = !Locale.preferredLanguages.contains { $0.hasPrefix("ar") }
        }
    }

    func choose(english: Bool) {
        isEnglish = english
        UserDefaults.standard.set(english ? "en" : "ar", forKey: Self.key)
        useForSystemParts()
    }

    func windowTurned() { turns += 1 }

    /// Tells the system which language this app is in. It is read only when the app starts, so
    /// this also runs before launch, and then the app starts in the right direction by itself.
    func matchSystemParts() {
        if Locale.preferredLanguages.first?.hasPrefix(isEnglish ? "en" : "ar") != true { useForSystemParts() }
    }

    private func useForSystemParts() {
        UserDefaults.standard.set([isEnglish ? "en" : "ar"], forKey: "AppleLanguages")
    }

    var locale: Locale { Locale(identifier: isEnglish ? "en" : "ar") }
}

/// The same text in both languages, side by side, so neither is forgotten when one changes.
func L(_ arabic: String, _ english: String) -> String {
    LanguageStore.shared.isEnglish ? english : arabic
}

extension Int {
    /// ٣٣ in Arabic, 33 in English.
    var digits: String { LanguageStore.shared.isEnglish ? String(self) : arabic }
}
