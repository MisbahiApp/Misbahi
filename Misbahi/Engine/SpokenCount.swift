import Foundation

/// When to say the count aloud, for people who are not looking at the screen or cannot see it.
enum SpokenCount {
    /// True when counting from `old` to `new` reaches or passes a multiple of `step`.
    static func isDue(from old: Int, to new: Int, every step: Int) -> Bool {
        step > 0 && new > old && new / step > old / step
    }

    private static let questions = ["كم وصلت", "كم وصلنا", "وين وصلت", "وين وصلنا", "كم العدد", "كم صار العدد", "كم سبحت", "كم عديت", "كم باقي"].map(ArabicText.normalize)

    /// How many times the user has asked for the count in this transcript.
    static func questionCount(in transcript: String) -> Int {
        let text = " " + ArabicText.normalize(transcript) + " "
        return questions.reduce(0) { $0 + text.components(separatedBy: " \($1) ").count - 1 }
    }
}
