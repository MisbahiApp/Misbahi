import Foundation

/// Arabic normalisation so that spelling, diacritics and spacing never affect counting.
enum ArabicText {
    /// Lower-cased, diacritics removed, letter variants unified, words separated by one space.
    static func normalize(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        var pendingSpace = false
        for scalar in text.lowercased().unicodeScalars {
            let v = scalar.value
            // Diacritics, Quranic marks, tatweel and the stand-alone hamza are dropped.
            if (0x0610...0x061A).contains(v) || (0x064B...0x065F).contains(v) || v == 0x0670
                || (0x06D6...0x06ED).contains(v) || v == 0x0640 || v == 0x0621 { continue }
            let mapped: Unicode.Scalar
            switch v {
            case 0x0622, 0x0623, 0x0625, 0x0671: mapped = "ا"
            case 0x0649, 0x0626: mapped = "ي"
            case 0x0629: mapped = "ه"
            case 0x0624: mapped = "و"
            case 0x0660...0x0669: mapped = Unicode.Scalar(UInt8(v - 0x0660 + 48))
            default: mapped = scalar
            }
            let m = mapped.value
            let keep = (0x0621...0x064A).contains(m) || (97...122).contains(m) || (48...57).contains(m)
            if keep {
                if pendingSpace && !out.isEmpty { out.append(" ") }
                pendingSpace = false
                out.append(mapped)
            } else {
                pendingSpace = true
            }
        }
        return String(out)
    }

    /// Normalised letters with no spaces, as scalars for fast matching.
    static func compact(_ text: String) -> [Unicode.Scalar] {
        normalize(text).unicodeScalars.filter { $0 != " " }
    }
}

extension Int {
    /// Arabic-Indic digits without grouping: ٣٣
    var arabic: String {
        String(String(self).map { ch -> Character in
            guard let d = ch.wholeNumberValue, let s = Unicode.Scalar(0x0660 + UInt32(d)) else { return ch }
            return Character(s)
        })
    }
}
