import Foundation
import UserNotifications

struct Verse: Codable, Hashable {
    let kind: String
    let surah: String
    let ref: String
    let text: String
    let surahEn: String
    let textEn: String

    var heading: String { L("\(kind) اليوم", kind == "بشرى" ? "Glad tidings for today" : "Wisdom for today") }

    /// What is shared and sent as a notification.
    var shareText: String {
        LanguageStore.shared.isEnglish ? "\(quoted)\n\(textEn)\n\(source)" : "\(quoted)\n\(source)"
    }

    /// The marks keep the brackets the right way round inside English screens.
    var quoted: String { "\u{200F}﴿\(text)﴾\u{200F}" }
    var source: String {
        let ayah = ref.split(separator: ":").last.flatMap { Int($0) } ?? 0
        return L("سورة \(surah)، الآية \(ayah.digits)", "Surah \(surahEn), verse \(ayah.digits)")
    }
}

struct DivineName: Codable, Hashable, Identifiable {
    let id: Int
    let name: String
    let call: String
    let meaning: String
    let reflection: String
    /// What repeating the name can awaken in us. A reflection, not a narration.
    let effect: String
    let nameEn: String
    let callEn: String
    let meaningEn: String
    let effectEn: String
    let reflectionEn: String

    var dhikr: Dhikr { .single("name-\(id)", call) }
}

/// Verses and names shipped inside the app, so they work offline.
struct DailyContent: Codable {
    let verses: [Verse]
    let names: [DivineName]

    static let shared: DailyContent = {
        guard let url = Bundle.main.url(forResource: "content", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let content = try? JSONDecoder().decode(DailyContent.self, from: data) else {
            return DailyContent(verses: [], names: [])
        }
        return content
    }()

    static let virtueVerse = "وَلِلَّهِ الْأَسْمَاءُ الْحُسْنَىٰ فَادْعُوهُ بِهَا"
    static let virtueHadith = "إن لله تسعة وتسعين اسماً، مئة إلا واحداً، من أحصاها دخل الجنة"

    func verse(on date: Date) -> Verse? { verses.isEmpty ? nil : verses[Self.dayNumber(date) % verses.count] }
    func name(on date: Date) -> DivineName? { names.isEmpty ? nil : names[Self.dayNumber(date) % names.count] }

    /// Whole days since 1970 by the phone's own calendar date, so it changes at local midnight.
    static func dayNumber(_ date: Date) -> Int {
        let local = Calendar.current.dateComponents([.era, .year, .month, .day], from: date)
        var utc = Calendar(identifier: Calendar.current.identifier)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let day = utc.date(from: local) ?? date
        return max(0, Int((day.timeIntervalSince1970 / 86_400).rounded(.down)))
    }
}

/// Optional morning notification with that day's verse.
enum DailyReminder {
    static let enabledKey = "dailyVerse"
    static let minutesKey = "dailyVerseMinutes"
    static let defaultMinutes = 7 * 60

    /// Schedules the next 30 days. Called again whenever the app opens.
    static func refresh() async {
        let center = UNUserNotificationCenter.current()
        let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("daily-") }
        center.removePendingNotificationRequests(withIdentifiers: old)
        guard UserDefaults.standard.bool(forKey: enabledKey) else { return }
        let minutes = UserDefaults.standard.object(forKey: minutesKey) as? Int ?? defaultMinutes
        let calendar = Calendar.current
        for offset in 0..<30 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: Date()),
                  let time = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day),
                  time > Date(), let verse = DailyContent.shared.verse(on: day) else { continue }
            let content = UNMutableNotificationContent()
            content.title = verse.heading
            content.body = verse.shareText
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: time)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "daily-\(offset)", content: content, trigger: trigger))
        }
    }

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }
}
