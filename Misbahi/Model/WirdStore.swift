import Foundation
import Observation
import UserNotifications

/// The daily portion, its progress, and the last page opened. Kept on the phone.
@MainActor
@Observable
final class WirdStore {
    private struct Saved: Codable {
        var plan: WirdPlan?
        var progress: WirdProgress
        var lastPage: Int
    }

    private(set) var plan: WirdPlan?
    private(set) var progress = WirdProgress()
    private(set) var lastPage = 1
    private let defaults: UserDefaults
    private static let key = "wird"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            plan = saved.plan
            progress = saved.progress
            lastPage = min(max(saved.lastPage, 1), Quran.pageCount)
        }
    }

    func isDoneToday(_ now: Date = Date()) -> Bool { progress.lastDoneDay == Store.dayKey(now) }

    /// The portion waiting to be read. After finishing today's, this is tomorrow's.
    func portion(in quran: Quran) -> ClosedRange<Int>? {
        plan.map { WirdEngine.portion($0, from: progress.position, in: quran.index) }
    }

    func setPlan(_ new: WirdPlan, startingAt position: Int?) {
        plan = new
        if let position, position != progress.position {
            progress.position = position
            progress.lastDoneDay = nil
        }
        save()
    }

    func removePlan() {
        plan = nil
        save()
    }

    func finishPortion(in quran: Quran, now: Date = Date()) {
        guard let portion = self.portion(in: quran) else { return }
        progress = WirdEngine.finish(portion, day: Store.dayKey(now), progress: progress, in: quran.index)
        save()
    }

    func opened(page: Int) {
        guard page != lastPage else { return }
        lastPage = page
        save(refreshReminders: false)
    }

    private func save(refreshReminders: Bool = true) {
        if let data = try? JSONEncoder().encode(Saved(plan: plan, progress: progress, lastPage: lastPage)) { defaults.set(data, forKey: Self.key) }
        if refreshReminders { Task { await self.refreshReminders() } }
    }

    /// Schedules the next two weeks. A finished day is skipped, so nobody is reminded of what they have read.
    func refreshReminders() async {
        let center = UNUserNotificationCenter.current()
        let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("wird-") }
        center.removePendingNotificationRequests(withIdentifiers: old)
        guard let plan, plan.remindsDaily, let quran = await Quran.load(), let portion = self.portion(in: quran) else { return }
        let text = quran.describe(portion, unit: plan.unit)
        let calendar = Calendar.current
        for offset in 0..<14 {
            if offset == 0, isDoneToday() { continue }
            guard let day = calendar.date(byAdding: .day, value: offset, to: Date()),
                  let time = calendar.date(bySettingHour: plan.minutes / 60, minute: plan.minutes % 60, second: 0, of: day),
                  time > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.title = L("وردك اليوم: \(text.title)", "Today's reading: \(text.title)")
            content.body = text.places
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: time)
            try? await center.add(UNNotificationRequest(identifier: "wird-\(offset)", content: content,
                                                        trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }
}
