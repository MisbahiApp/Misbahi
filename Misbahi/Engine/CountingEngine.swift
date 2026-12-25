import Foundation

/// One stage of a dhikr: the phrases accepted for it, and how many are needed.
struct CountingStage {
    let patterns: [[Unicode.Scalar]]
    let target: Int?
}

struct CountState: Equatable {
    var stage = 0
    var count = 0
    var total = 0
    var isFinished = false
}

/// Pure functions: the same transcript always gives the same count, so a revised
/// partial result from the recogniser can never be counted twice.
enum CountingEngine {
    /// How many letters may differ. Very short phrases must match exactly.
    static func tolerance(for length: Int) -> Int {
        if length <= 4 { return 0 }
        if length <= 7 { return 1 }
        return Int(Double(length) * 0.28)
    }

    /// End index (exclusive) of the next approximate occurrence of `pattern`, searching from `start`.
    static func nextMatch(in text: [Unicode.Scalar], pattern: [Unicode.Scalar], from start: Int) -> Int? {
        let m = pattern.count
        guard m > 0, start < text.count else { return nil }
        let lookAhead = max(1, m / 3)
        var column = Array(0...m)
        var best = tolerance(for: m) + 1
        var end: Int?
        for j in start..<text.count {
            var diagonal = column[0]
            for i in 1...m {
                let up = column[i]
                let cost = pattern[i - 1] == text[j] ? 0 : 1
                column[i] = min(diagonal + cost, up + 1, column[i - 1] + 1)
                diagonal = up
            }
            if column[m] < best {
                best = column[m]
                end = j + 1
                if best == 0 { return end }
            } else if let e = end, j + 1 - e >= lookAhead {
                return e
            }
        }
        return end
    }

    /// Reads `transcript` from the beginning, continuing from `state`.
    static func advance(_ stages: [CountingStage], from state: CountState, transcript: String) -> CountState {
        let text = ArabicText.compact(transcript)
        var s = state
        var position = 0
        while !s.isFinished {
            var earliest: Int?
            for pattern in stages[s.stage].patterns {
                if let e = nextMatch(in: text, pattern: pattern, from: position) {
                    earliest = min(earliest ?? e, e)
                }
            }
            guard let end = earliest else { break }
            position = end
            s = increment(stages, s)
        }
        return s
    }

    static func increment(_ stages: [CountingStage], _ state: CountState) -> CountState {
        var s = state
        guard !s.isFinished else { return s }
        s.count += 1
        s.total += 1
        if stages.count > 1, let target = stages[s.stage].target, s.count >= target {
            if s.stage + 1 < stages.count {
                s.stage += 1
                s.count = 0
            } else {
                s.isFinished = true
            }
        }
        return s
    }

    static func decrement(_ stages: [CountingStage], _ state: CountState) -> CountState {
        var s = state
        guard s.total > 0, !s.isFinished else { return s }
        if s.count == 0, s.stage > 0 {
            s.stage -= 1
            s.count = stages[s.stage].target ?? 1
        }
        s.count -= 1
        s.total -= 1
        return s
    }
}
