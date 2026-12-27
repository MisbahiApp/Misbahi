import Foundation

/// Where every verse sits. Index 0 is al-Fatiha 1; the last is an-Nas 6.
struct QuranIndex {
    /// Madinah Mushaf page, 1...604.
    let pages: [Int]
    /// Quarter of a hizb, 1...240. Eight make a juz, four make a hizb.
    let quarters: [Int]
    let surahs: [Int]

    var count: Int { pages.count }

    func group(_ unit: WirdPlan.Unit, of index: Int) -> Int {
        switch unit {
        case .page: return pages[index]
        case .quarter: return quarters[index]
        case .hizb: return (quarters[index] - 1) / 4 + 1
        case .juz: return (quarters[index] - 1) / 8 + 1
        case .surah: return surahs[index]
        }
    }

    func firstIndex(_ unit: WirdPlan.Unit, _ number: Int) -> Int? {
        var low = 0
        var high = count
        while low < high {
            let mid = (low + high) / 2
            if group(unit, of: mid) < number { low = mid + 1 } else { high = mid }
        }
        return low < count && group(unit, of: low) == number ? low : nil
    }
}

/// What the reader agreed to read each day.
struct WirdPlan: Codable, Equatable {
    enum Unit: String, Codable, CaseIterable { case page, quarter, hizb, juz, surah }

    var unit: Unit = .hizb
    var amount = 1
    var remindsDaily = false
    var minutes = 20 * 60

    static func limit(_ unit: Unit) -> Int {
        switch unit {
        case .page: return 100
        case .quarter: return 16
        case .hizb: return 10
        case .juz: return 10
        case .surah: return 20
        }
    }

    /// The plan in pages that finishes the whole Mushaf in about `days`.
    static func pagesPerDay(finishingIn days: Int) -> Int { Int((604.0 / Double(max(days, 1))).rounded(.up)) }
}

/// Progress through the Mushaf. A missed day moves nothing: the same wird simply waits.
struct WirdProgress: Codable, Equatable {
    /// First verse not yet read.
    var position = 0
    var lastDoneDay: String?
    var daysDone = 0
    var completions = 0
}

enum WirdEngine {
    /// Today's verses: from the reading position to the end of the agreed amount.
    static func portion(_ plan: WirdPlan, from position: Int, in index: QuranIndex) -> ClosedRange<Int> {
        let start = min(max(position, 0), index.count - 1)
        let last = index.group(plan.unit, of: start) + max(plan.amount, 1) - 1
        var end = start
        var step = index.count
        // Groups only ever go up, so the last verse in range is found by halving jumps.
        while step > 0 {
            while end + step < index.count, index.group(plan.unit, of: end + step) <= last { end += step }
            step /= 2
        }
        return start...end
    }

    static func finish(_ portion: ClosedRange<Int>, day: String, progress: WirdProgress, in index: QuranIndex) -> WirdProgress {
        var next = progress
        if next.lastDoneDay != day { next.daysDone += 1 }
        next.lastDoneDay = day
        next.position = portion.upperBound + 1
        if next.position >= index.count {
            next.position = 0
            next.completions += 1
        }
        return next
    }

    /// Days left to finish the Mushaf at this pace.
    static func daysToFinish(_ plan: WirdPlan, from position: Int, in index: QuranIndex) -> Int {
        let start = min(max(position, 0), index.count - 1)
        let groups = index.group(plan.unit, of: index.count - 1) - index.group(plan.unit, of: start) + 1
        return (groups + max(plan.amount, 1) - 1) / max(plan.amount, 1)
    }
}
