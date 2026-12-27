import Foundation
import Observation

/// The app speaks Arabic or English. The choice is made inside the app, because many people
/// here keep their phone in English and still want this app in Arabic.
@Observable
final class LanguageStore: @unchecked Sendable {
    static let shared = LanguageStore()
    static let key = "language"

    private(set) var isEnglish: Bool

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
