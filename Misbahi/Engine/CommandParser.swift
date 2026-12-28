import Foundation

/// Understands requests such as «ابيك تعد لي كم مرة أقول … ونبهني عند ١٠٠».
struct VoiceCommand: Equatable {
    var isZahra = false
    var phrase = ""
    var target: Int?
    /// True when a request word (عد / أقول …) was heard, not just the dhikr itself.
    var isExplicit = false
    /// True for a looser request (أبي / خلنا / يلا …). Enough to open a dhikr we know, but
    /// not to save a new one, because people say these words in ordinary talk.
    var isWish = false
}

enum CommandParser {
    private static let sayWords: Set<String> = ["اقول", "قول", "اردد", "اكرر", "اقولها", "بقول", "باقول", "ساقول", "نقول", "بنقول", "نردد", "بردد", "بكرر"]
    private static let countWords: Set<String> = [
        "تعد", "عد", "تعدلي", "عدلي", "احسب", "تحسب", "احسبلي", "تحسبلي", "عدي", "احسبي", "يعد", "تعدين", "عديلي",
        "احسبيلي", "عدلنا", "احسبلنا", "حاسب", "تحسبين", "تعدون", "عدوا"
    ]
    private static let wishWords: Set<String> = [
        "ابيك", "ابي", "ابغاك", "ابغي", "ابا", "نبي", "نبغي", "ودي", "بغيت", "اريد", "اريدك", "نريد", "خل", "خلني", "خلنا", "خلينا", "خليني",
        "يلا", "يالله", "ابدا", "نبدا", "ابدي", "نبدي", "ابدالي", "شغل", "شغلي", "افتح", "افتحي", "افتحلي", "حط", "حطي", "حطلي", "سوي", "سولي",
        "سجل", "سجلي", "ممكن", "بسوي", "عطني", "عطيني", "اعطني"
    ]
    private static let fillers: Set<String> = [
        "لي", "لنا", "معي", "معاي", "كم", "مره", "مرات", "اذا", "لما", "انا", "كل", "ذكر", "عدد", "تسبيحه", "تسبيح", "التسبيح", "هدف", "هدفي", "الهدف", "لو", "سمحت", "سمحتي", "الحين"
    ]
    private static let remindWords: Set<String> = [
        "نبهني", "نبهيني", "تنبهني", "تنبهيني", "نبهنا", "خبرني", "خبريني", "تخبرني", "ذكرني", "ذكريني", "وقفني", "وقفيني", "وقف", "علمني", "علميني", "بلغني", "قلي", "قولي"
    ]
    /// Followed straight away by a number, these give the goal: «لين ١٠٠», «هدفي ألف».
    private static let goalWords: Set<String> = ["هدف", "هدفي", "الهدف", "والهدف", "لين", "الين", "الي", "حتي", "لحد", "لغايه"]
    /// What follows these is about the person, not part of the dhikr.
    private static let endWords: Set<String> = ["وانا", "عشان", "علشان", "الحين", "رجاء"]
    private static let timesWords: Set<String> = ["مره", "مرات", "مرا"]
    /// Ways of naming a dhikr without saying it.
    private static let names: [String: String] = {
        let groups: [(String, [String])] = [
            ("أستغفر الله", ["استغفر", "نستغفر", "بستغفر", "استغفار", "الاستغفار", "اقول استغفار"]),
            ("سبحان الله", ["اسبح", "نسبح", "بسبح", "سبح", "اسبح الله"]),
            ("الحمد لله", ["احمد", "احمد الله", "نحمد الله", "التحميد", "تحميد", "الحمد"]),
            ("الله أكبر", ["تكبير", "التكبير", "تكبيرات", "نكبر"]),
            ("لا إله إلا الله", ["اهلل", "نهلل", "تهليل", "التهليل"]),
            ("لا حول ولا قوة إلا بالله", ["حوقله", "الحوقله", "احوقل", "لا حول"]),
            ("اللهم صلِّ على محمد وآل محمد", [
                "اصلي علي النبي", "نصلي علي النبي", "بصلي علي النبي", "الصلاه علي النبي", "صلاه علي النبي", "اصلي علي محمد", "نصلي علي محمد",
                "الصلاه علي محمد", "الصلاه علي الرسول", "اصلي علي الرسول", "صلوات", "الصلوات", "صلوات علي النبي", "الصلاه علي النبي محمد"
            ])
        ]
        return Dictionary(groups.flatMap { group in group.1.map { ($0, group.0) } }, uniquingKeysWith: { first, _ in first })
    }()
    private static let numbers: [String: Int] = [
        "واحد": 1, "اثنين": 2, "ثلاث": 3, "ثلاثه": 3, "اربع": 4, "اربعه": 4, "خمس": 5, "خمسه": 5, "ست": 6, "سته": 6,
        "سبع": 7, "سبعه": 7, "ثمان": 8, "ثمانيه": 8, "تسع": 9, "تسعه": 9, "عشر": 10, "عشره": 10, "عشرين": 20, "عشرون": 20,
        "ثلاثين": 30, "ثلاثون": 30, "اربعين": 40, "اربعون": 40, "خمسين": 50, "خمسون": 50, "ستين": 60, "ستون": 60,
        "سبعين": 70, "سبعون": 70, "ثمانين": 80, "ثمانون": 80, "تسعين": 90, "تسعون": 90, "ميه": 100, "مايه": 100, "مييه": 100,
        "ميتين": 200, "مايتين": 200, "ثلاثميه": 300, "اربعميه": 400, "خمسميه": 500, "ستميه": 600, "سبعميه": 700, "ثمانميه": 800, "ثمنميه": 800,
        "تسعميه": 900, "الف": 1000, "الاف": 1000, "الفين": 2000
    ]

    static func parse(_ text: String) -> VoiceCommand {
        var raw = separateDigits(text).split(whereSeparator: \.isWhitespace).map(String.init).filter { !ArabicText.normalize($0).isEmpty }
        var words = raw.map { ArabicText.normalize($0).replacingOccurrences(of: " ", with: "") }
        guard !words.isEmpty else { return VoiceCommand() }

        let joined = words.joined(separator: " ")
        if joined.contains("تسبيح"), joined.contains("زهرا") || joined.contains("فاطمه") {
            return VoiceCommand(isZahra: true, isExplicit: true)
        }

        var result = VoiceCommand()
        let namesTasbih = words.contains { ["تسبيح", "التسبيح", "تسبيحه"].contains($0) }

        // The goal: «ونبهني عند ١٠٠», «لين ١٠٠», «هدفي ألف».
        if let goal = goal(in: words) {
            result.target = goal.value
            if goal.isReminder { result.isExplicit = true }
            let before = words[..<goal.start]
            if before.allSatisfy({ isLeadIn($0) }) {
                // The goal came first: «نبهني عند ١٠٠ سبحان الله».
                if before.contains(where: { sayWords.contains($0) || countWords.contains($0) }) { result.isExplicit = true }
                if before.contains(where: { wishWords.contains($0) }) { result.isWish = true }
                raw.removeFirst(goal.next)
                words.removeFirst(goal.next)
            } else {
                raw.removeLast(words.count - goal.start)
                words.removeLast(words.count - goal.start)
            }
        }

        var start = 0
        var end = words.count
        let trigger = words.firstIndex(where: { sayWords.contains($0) }) ?? words.firstIndex(where: { countWords.contains($0) })
        if let t = trigger {
            result.isExplicit = true
            start = t + 1
        }
        func skipLeadIn() {
            while start < end, fillers.contains(words[start]) || wishWords.contains(words[start]) {
                if words[start] == "انا", start + 1 < end, words[start + 1] == "لله" { return } // إنا لله وإنا إليه راجعون
                if wishWords.contains(words[start]) { result.isWish = true }
                start += 1
            }
        }
        skipLeadIn()

        // «عد لي مية مرة سبحان الله», «١٠٠ أستغفر الله»
        if start < end, let n = number(words, at: start), n.next < end {
            if result.target == nil { result.target = n.value }
            start = n.next
            skipLeadIn()
        }
        // «سبحان الله … وأنا أطبخ», «… لو سمحت»
        if let cut = words.indices.first(where: { i in
            guard i > start, i < end else { return false }
            if words[i] == "وانا" { return i + 1 >= end || words[i + 1] != "اليه" }
            return endWords.contains(words[i]) || (["لو", "من"].contains(words[i]) && i + 1 < end && ["سمحت", "سمحتي", "فضلك"].contains(words[i + 1]))
        }) { end = cut }
        // «عد لي سبحان الله مية مرة», «سبحان الله ١٠٠»
        let saysTimes = end > start && timesWords.contains(words[end - 1])
        let numberEnd = saysTimes ? end - 1 : end
        if numberEnd - start >= 2 {
            var found: (start: Int, value: Int)?
            // «وثلاثين» is only a number after «ثلاثة», so keep looking back past words that fail alone.
            for q in stride(from: numberEnd - 1, to: max(start, numberEnd - 6), by: -1) {
                if let n = number(words, at: q), n.next == numberEnd { found = (q, n.value) }
            }
            if let found, saysTimes || found.value >= 3 {
                if result.target == nil { result.target = found.value }
                end = found.start
            }
        }
        // «أستغفر الله كم مرة»
        while end - start > 1, timesWords.contains(words[end - 1]) || words[end - 1] == "كم" { end -= 1 }

        if start < end { result.phrase = raw[start..<end].joined(separator: " ") }
        let asked = result.isExplicit || result.isWish || result.target != nil
        if asked {
            let said = start < end ? words[start..<end].joined(separator: " ") : ""
            if let named = names[said] ?? (said.isEmpty && namesTasbih ? "سبحان الله" : nil) { result.phrase = named }
        }
        if result.isExplicit { result.isWish = false }
        return result
    }

    private static func isLeadIn(_ word: String) -> Bool {
        fillers.contains(word) || wishWords.contains(word) || sayWords.contains(word) || countWords.contains(word)
    }

    /// «١٠٠مرة» → «١٠٠ مرة»
    private static func separateDigits(_ text: String) -> String {
        var out = ""
        for ch in text {
            if let last = out.last, last.isNumber != ch.isNumber, last.isNumber || last.isLetter, ch.isNumber || ch.isLetter { out.append(" ") }
            out.append(ch)
        }
        return out
    }

    private static func goal(in words: [String]) -> (start: Int, value: Int, next: Int, isReminder: Bool)? {
        func past(_ i: Int) -> Int { i < words.count && timesWords.contains(words[i]) ? i + 1 : i }
        for i in words.indices {
            if remindWords.contains(withoutWaw(words[i])) {
                for j in words.indices where j > i {
                    if let n = number(words, at: j) { return (i, n.value, past(n.next), true) }
                }
            }
            if goalWords.contains(words[i]), let n = number(words, at: i + 1) { return (i, n.value, past(n.next), false) }
        }
        return nil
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
