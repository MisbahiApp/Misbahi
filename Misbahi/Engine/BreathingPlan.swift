import Foundation

/// Timing for the morning breath: inhale 4, hold 4, exhale 4, three times.
struct BreathingPlan {
    enum Phase: Int, CaseIterable {
        case inhale, hold, exhale

        var title: String {
            switch self {
            case .inhale: return L("شهيق", "Breathe in")
            case .hold: return L("احبس النفس", "Hold")
            case .exhale: return L("زفير", "Breathe out")
            }
        }

        /// What the heart says in this phase. The held breath is silent.
        var words: String {
            switch self {
            case .inhale: return L("يا رب", "Ya Rabb")
            case .hold: return ""
            case .exhale: return L("يا الله", "Ya Allah")
            }
        }
    }

    enum Moment: Equatable {
        case getReady
        /// `second` counts 1...4 and `progress` runs 0..<1 through the phase.
        case breathing(round: Int, phase: Phase, second: Int, progress: Double)
        case finished
    }

    var seconds = 4
    var rounds = 3
    var leadIn = 3.0

    func moment(at elapsed: Double) -> Moment {
        let time = elapsed - leadIn
        if time < 0 { return .getReady }
        let length = Double(seconds)
        let index = Int(time / length)
        guard index < rounds * Phase.allCases.count, let phase = Phase(rawValue: index % Phase.allCases.count) else { return .finished }
        let inPhase = time - Double(index) * length
        return .breathing(round: index / Phase.allCases.count, phase: phase, second: min(Int(inPhase) + 1, seconds), progress: inPhase / length)
    }

    /// Changes once per phase: -1 before the start, then 0, 1, 2 …
    func step(at elapsed: Double) -> Int {
        switch moment(at: elapsed) {
        case .getReady: return -1
        case .breathing(let round, let phase, _, _): return round * Phase.allCases.count + phase.rawValue
        case .finished: return rounds * Phase.allCases.count
        }
    }
}
