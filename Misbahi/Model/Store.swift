import Foundation
import Observation

/// Everything is kept in one small file on the phone. Nothing is uploaded.
@MainActor
@Observable
final class Store {
    private struct Saved: Codable {
        var custom: [Dhikr]
        var targets: [String: Int]
        var history: [String: [String: Int]]
        var titles: [String: String]
    }

    private(set) var custom: [Dhikr] = Dhikr.starterCustom
    private(set) var targets: [String: Int] = [:]
    /// day → dhikr id → count
    private(set) var history: [String: [String: Int]] = [:]
    private(set) var titles: [String: String] = [:]

    private let fileURL: URL

    init(fileURL: URL? = nil) {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.fileURL = fileURL ?? folder.appendingPathComponent("misbahi.json")
        if let data = try? Data(contentsOf: self.fileURL), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            custom = saved.custom
            targets = saved.targets
            history = saved.history
            titles = saved.titles
        }
    }

    var library: [Dhikr] { custom + Dhikr.suggestions }

    func target(for dhikr: Dhikr) -> Int? {
        dhikr.isSequence ? nil : targets[dhikr.id]
    }

    func setTarget(_ value: Int?, for dhikr: Dhikr) {
        targets[dhikr.id] = value
        save()
    }

    func upsert(_ dhikr: Dhikr) {
        if let i = custom.firstIndex(where: { $0.id == dhikr.id }) { custom[i] = dhikr } else { custom.insert(dhikr, at: 0) }
        save()
    }

    func delete(_ dhikr: Dhikr) {
        custom.removeAll { $0.id == dhikr.id }
        targets[dhikr.id] = nil
        save()
    }

    func record(_ delta: Int, for dhikr: Dhikr) {
        let day = Self.dayKey(Date())
        var counts = history[day] ?? [:]
        counts[dhikr.id] = max(0, (counts[dhikr.id] ?? 0) + delta)
        history[day] = counts
        titles[dhikr.id] = dhikr.title
        save()
    }

    func total(on date: Date) -> Int {
        (history[Self.dayKey(date)] ?? [:]).values.reduce(0, +)
    }

    func clearHistory() {
        history = [:]
        save()
    }

    static func dayKey(_ date: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", locale: Locale(identifier: "en_US_POSIX"), c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private func save() {
        let saved = Saved(custom: custom, targets: targets, history: history, titles: titles)
        guard let data = try? JSONEncoder().encode(saved) else { return }
        // Must stay writable while the phone is locked, because counting continues then.
        try? data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
