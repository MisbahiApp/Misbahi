import Foundation

struct Surah: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    let nameEn: String
    let meaningEn: String
    let isMeccan: Bool
    let count: Int

    var title: String { L("سورة \(name)", "Surah \(nameEn)") }
    var shortTitle: String { L(name, nameEn) }
}

/// The whole Mushaf, read from the app itself so it works offline.
/// Text: Tanzil Project (tanzil.net), CC BY 3.0, unchanged. See quran-LICENSE.txt.
final class Quran: @unchecked Sendable {
    let surahs: [Surah]
    let verses: [String]
    let index: QuranIndex
    /// Index of the first verse of each surah.
    let starts: [Int]

    static let basmala = "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"
    static let pageCount = 604
    /// Nil only if the files were left out of the build, which the tests check.
    static let shared: Quran? = Quran()

    /// Reads the files away from the main thread the first time.
    static func load() async -> Quran? { await Task.detached(priority: .userInitiated) { Quran.shared }.value }

    private struct Meta: Codable {
        let surahs: [Surah]
        let pages: [Int]
        let quarters: [Int]
    }

    private init?() {
        guard let textURL = Bundle.main.url(forResource: "quran-text", withExtension: "txt"),
              let metaURL = Bundle.main.url(forResource: "quran-index", withExtension: "json"),
              let text = try? String(contentsOf: textURL, encoding: .utf8),
              let data = try? Data(contentsOf: metaURL),
              let meta = try? JSONDecoder().decode(Meta.self, from: data) else { return nil }
        verses = text.components(separatedBy: "\n")
        guard verses.count == meta.pages.count, verses.count == meta.quarters.count else { return nil }
        surahs = meta.surahs
        var firsts: [Int] = []
        var owner: [Int] = []
        for surah in meta.surahs {
            firsts.append(owner.count)
            owner.append(contentsOf: Array(repeating: surah.id, count: surah.count))
        }
        guard owner.count == verses.count else { return nil }
        starts = firsts
        index = QuranIndex(pages: meta.pages, quarters: meta.quarters, surahs: owner)
    }

    func surah(at verse: Int) -> Surah { surahs[index.surahs[verse] - 1] }
    func number(at verse: Int) -> Int { verse - starts[index.surahs[verse] - 1] + 1 }
    func page(at verse: Int) -> Int { index.pages[verse] }
    func juz(at verse: Int) -> Int { index.group(.juz, of: verse) }

    func verses(onPage page: Int) -> Range<Int> {
        let first = index.firstIndex(.page, page) ?? 0
        let next = index.firstIndex(.page, page + 1) ?? verses.count
        return first..<next
    }

    func place(_ verse: Int) -> String { "\(surah(at: verse).shortTitle) \(number(at: verse).digits)" }

    /// «الحزب ٣ · البقرة ٧٥ – البقرة ٩١»
    func describe(_ portion: ClosedRange<Int>, unit: WirdPlan.Unit) -> (title: String, places: String) {
        let from = index.group(unit, of: portion.lowerBound)
        let to = index.group(unit, of: portion.upperBound)
        let title: String
        switch unit {
        case .surah:
            title = from == to ? surahs[from - 1].title : L("من \(surahs[from - 1].name) إلى \(surahs[to - 1].name)", "\(surahs[from - 1].nameEn) to \(surahs[to - 1].nameEn)")
        default:
            let numbers = from == to ? from.digits : L("\(from.digits) إلى \(to.digits)", "\(from.digits) to \(to.digits)")
            title = "\(unit.name) \(numbers)"
        }
        return (title, L("من \(place(portion.lowerBound)) إلى \(place(portion.upperBound))", "\(place(portion.lowerBound)) to \(place(portion.upperBound))"))
    }
}

extension WirdPlan.Unit {
    var name: String {
        switch self {
        case .page: return L("الصفحة", "Page")
        case .quarter: return L("ربع الحزب", "Quarter-hizb")
        case .hizb: return L("الحزب", "Hizb")
        case .juz: return L("الجزء", "Juz")
        case .surah: return L("السورة", "Surah")
        }
    }

    /// For the amount: «عدد الأحزاب في اليوم».
    var pluralName: String {
        switch self {
        case .page: return L("الصفحات", "Pages")
        case .quarter: return L("أرباع الأحزاب", "Quarter-hizbs")
        case .hizb: return L("الأحزاب", "Hizbs")
        case .juz: return L("الأجزاء", "Juz")
        case .surah: return L("السور", "Surahs")
        }
    }
}
