import Foundation

/// Understands requests such as «ابيك تعد لي كم مرة أقول … ونبهني عند ١٠٠».
struct VoiceCommand: Equatable {
    var isZahra = false
    var phrase = ""
    var target: Int?
    /// True when a request word (عد / أقول …) was heard, not just the dhikr itself.
    var isExplicit = false
}

enum CommandParser {
    private static let sayWords: Set<String> = ["اقول", "قول", "اردد", "اكرر", "اقولها"]
    private static let countWords: Set<String> = ["تعد", "عد", "تعدلي", "عدلي", "احسب", "تحسب", "احسبلي", "تحسبلي", "عدي", "احسبي", "يعد"]
    private static let fillers: Set<String> = ["لي", "معي", "كم", "مره", "مرات", "ابيك", "ابي", "ابغاك", "ابغي", "اذا", "لما", "انا", "كل", "ذكر", "عدد", "تسبيحه", "تسبيح"]
    private static let remindWords: Set<String> = ["نبهني", "نبهيني", "تنبهني", "خبرني", "خبريني", "ذكرني", "وقفني", "علمني"]
    private static let timesWords: Set<String> = ["مره", "مرات", "مرا"]
    private static let numbers: [String: Int] = [
        "واحد": 1, "اثنين": 2, "ثلاث": 3, "ثلاثه": 3, "اربع": 4, "اربعه": 4, "خمس": 5, "خمسه": 5, "ست": 6, "سته": 6,
        "سبع": 7, "سبعه": 7, "ثمان": 8, "ثمانيه": 8, "تسع": 9, "تسعه": 9, "عشر": 10, "عشره": 10, "عشرين": 20, "عشرون": 20,
        "ثلاثين": 30, "ثلاثون": 30, "اربعين": 40, "اربعون": 40, "خمسين": 50, "خمسون": 50, "ستين": 60, "ستون": 60,
        "سبعين": 70, "سبعون": 70, "ثمانين": 80, "ثمانون": 80, "تسعين": 90, "تسعون": 90, "ميه": 100, "مايه": 100, "مييه": 100,
        "ميتين": 200, "مايتين": 200, "ثلاثميه": 300, "اربعميه": 400, "خمسميه": 500, "الف": 1000, "الفين": 2000
    ]

    static func parse(_ text: String) -> VoiceCommand {
        let raw = text.split(whereSeparator: \.isWhitespace).map(String.init).filter { !ArabicText.normalize($0).isEmpty }
        let words = raw.map { ArabicText.normalize($0).replacingOccurrences(of: " ", with: "") }
        guard !words.isEmpty else { return VoiceCommand() }

        let joined = words.joined(separator: " ")
        if joined.contains("تسبيح"), joined.contains("زهرا") || joined.contains("فاطمه") {
            return VoiceCommand(isZahra: true, isExplicit: true)
        }

        var result = VoiceCommand()
        var start = 0
        var end = words.count

        if let r = words.firstIndex(where: { remindWords.contains(withoutWaw($0)) }) {
            var i = r + 1
            while i < words.count {
                if let n = number(words, at: i) { result.target = n.value; break }
                i += 1
            }
            if result.target != nil { end = r }
        }

        let trigger = words[..<end].firstIndex(where: { sayWords.contains($0) })
            ?? words[..<end].firstIndex(where: { countWords.contains($0) })
        if let t = trigger {
            result.isExplicit = true
            start = t + 1
        }
        func skipFillers() { while start < end, fillers.contains(words[start]) { start += 1 } }
        skipFillers()

        // «عد لي مية مرة سبحان الله»
        if result.isExplicit, start < end, let n = number(words, at: start), n.next < end, timesWords.contains(words[n.next]) {
            if result.target == nil { result.target = n.value }
            start = n.next + 1
            skipFillers()
        }
        // «عد لي سبحان الله مية مرة»
        if end - start >= 3, timesWords.contains(words[end - 1]) {
            var numberStart: Int?
            // «وثلاثين» is only a number after «ثلاثة», so keep looking back past words that fail alone.
            for q in stride(from: end - 2, to: max(start, end - 7), by: -1) {
                if let n = number(words, at: q), n.next == end - 1 { numberStart = q }
            }
            if let s = numberStart {
                if result.target == nil { result.target = number(words, at: s)?.value }
                end = s
            }
        }
        if start < end { result.phrase = raw[start..<end].joined(separator: " ") }
        return result
    }

    private static func withoutWaw(_ word: String) -> String {
        word.hasPrefix("و") && word.count > 3 && !remindWords.contains(word) ? String(word.dropFirst()) : word
    }

    /// Reads digits or spoken Arabic numbers: «ثلاثة وثلاثين» → 33.
    static func number(_ words: [String], at index: Int) -> (value: Int, next: Int)? {
        var value = 0
        var i = index
        var found = false
        while i < words.count {
            let word = words[i]
            if let digits = Int(word) {
                if found { break }
                value = digits
                found = true
                i += 1
                break
            }
            if word == "و", found { i += 1; continue }
            var known = numbers[word]
            if known == nil, found, word.hasPrefix("و") { known = numbers[String(word.dropFirst())] }
            guard let n = known else { break }
            value = (n == 100 || n == 1000) && value > 0 && value < 10 ? value * n : value + n
            found = true
            i += 1
        }
        return found && value > 0 ? (min(value, 99_999), i) : nil
    }
}
