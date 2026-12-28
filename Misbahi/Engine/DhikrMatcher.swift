import Foundation

/// Finds which dhikr a person means, from what they said.
enum DhikrMatcher {
    /// Well-known phrases understood as soon as they are said, without being in the user's list.
    /// Short exclamations such as «يا الله» are left out: they are common in ordinary talk.
    static let common: [Dhikr] = [
        "أستغفر الله", "أستغفر الله وأتوب إليه", "أستغفر الله العظيم", "أستغفر الله العظيم وأتوب إليه",
        "سبحان الله وبحمده", "سبحان الله العظيم", "سبحان الله وبحمده سبحان الله العظيم",
        "سبحان الله والحمد لله ولا إله إلا الله والله أكبر", "الحمد لله رب العالمين",
        "لا إله إلا الله وحده لا شريك له", "لا إله إلا أنت سبحانك إني كنت من الظالمين",
        "لا حول ولا قوة إلا بالله العلي العظيم", "حسبي الله ونعم الوكيل", "حسبنا الله ونعم الوكيل",
        "اللهم صلِّ على محمد", "اللهم صلِّ وسلم على نبينا محمد", "اللهم صلِّ على محمد وعلى آل محمد",
        "يا حي يا قيوم برحمتك أستغيث", "إنا لله وإنا إليه راجعون"
    ].map { .single("common-" + ArabicText.normalize($0), $0) }

    /// The closest dhikr, and how many times it was said. `whole` is for a request that names
    /// one phrase: a longer phrase is then not taken as a shorter one inside it.
    static func find(_ phrase: String, in library: [Dhikr], whole: Bool) -> (dhikr: Dhikr, count: Int)? {
        let text = ArabicText.compact(phrase)
        guard !text.isEmpty else { return nil }
        var best: (dhikr: Dhikr, count: Int, error: Double)?
        for candidate in library + common where !candidate.isSequence {
            let count = CountingEngine.advance(candidate.stages, from: CountState(), transcript: phrase).total
            let pattern = ArabicText.compact(candidate.steps[0].text)
            guard count > 0, !pattern.isEmpty, !whole || Double(text.count) < Double(pattern.count) * 1.4 else { continue }
            let error = distance(text, Array(repeatElement(pattern, count: max(1, Int((Double(text.count) / Double(pattern.count)).rounded()))).joined()))
            if error < (best?.error ?? .infinity) { best = (candidate, count, error) }
        }
        return best.map { ($0.dhikr, $0.count) }
    }

    /// How much of `a` has to change to become `b`, as a share of `a`.
    private static func distance(_ a: [Unicode.Scalar], _ b: [Unicode.Scalar]) -> Double {
        var row = Array(0...b.count)
        for i in 1...a.count {
            var diagonal = row[0]
            row[0] = i
            for j in b.indices {
                let up = row[j + 1]
                row[j + 1] = min(diagonal + (a[i - 1] == b[j] ? 0 : 1), up + 1, row[j] + 1)
                diagonal = up
            }
        }
        return Double(row[b.count]) / Double(a.count)
    }
}
