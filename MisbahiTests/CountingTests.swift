#if canImport(UIKit)
import UIKit
#endif
import XCTest
@testable import Misbahi

final class CountingTests: XCTestCase {
    private let salawat = "اللهم صل على محمد وآل محمد"
    private let ghuyub = "يا علام الغيوب فلا يفوت شيء من علمه ولا يؤوده حفظه"

    private func rep(_ s: String, _ n: Int) -> String { Array(repeating: s, count: n).joined(separator: " ") }
    private func count(_ phrase: String, in text: String) -> Int {
        CountingEngine.advance(Dhikr.single("t", phrase).stages, from: CountState(), transcript: text).total
    }

    func testExactRepetition() {
        for n in [1, 33, 34, 100] {
            for p in ["سبحان الله", "الحمد لله", "الله أكبر", salawat, ghuyub, "لا إله إلا الله", "أستغفر الله ربي وأتوب إليه", "لا حول ولا قوة إلا بالله"] {
                XCTAssertEqual(count(p, in: rep(p, n)), n, p)
            }
        }
    }

    func testSpellingVariants() {
        XCTAssertEqual(count("سبحان الله", in: rep("سُبْحانَ الله", 5)), 5)
        XCTAssertEqual(count("الحمد لله", in: "الحمدلله الحمد لله الحمدلله"), 3)
        XCTAssertEqual(count("الله أكبر", in: "الله اكبر الله كبر الله أكبر الله كبير"), 4)
        XCTAssertEqual(count(salawat, in: "اللهم صلِ على محمد وال محمد اللهم صلي على محمد وعلى آل محمد"), 2)
        XCTAssertEqual(count(ghuyub, in: "يا علام الغيوب فلا يفوت شي من علمه ولا يؤده حفظه يا علام الغيوب ولا يفوت شيء من علمه ولا يعوده حفظه"), 2)
    }

    func testOtherSpeechIsIgnored() {
        XCTAssertEqual(count("سبحان الله", in: "وين الملح عطني الملعقة لو سمحت الأكل جاهز ان شاء الله"), 0)
        XCTAssertEqual(count("سبحان الله", in: "سبحان الله سبحان الله جيبي الملح سبحان الله"), 3)
        XCTAssertEqual(count("الله أكبر", in: "سبحان الله والحمد لله ولا إله إلا الله"), 0)
        XCTAssertEqual(count(salawat, in: "اللهم صل على محمد"), 0)
    }

    func testZahraSequence() {
        let all = rep("الله أكبر", 34) + " " + rep("الحمد لله", 33) + " " + rep("سبحان الله", 33)
        XCTAssertEqual(CountingEngine.advance(Dhikr.zahra.stages, from: CountState(), transcript: all),
                       CountState(stage: 2, count: 33, total: 100, isFinished: true))
        let first = CountingEngine.advance(Dhikr.zahra.stages, from: CountState(), transcript: rep("الله أكبر", 20))
        let second = CountingEngine.advance(Dhikr.zahra.stages, from: first, transcript: rep("الله أكبر", 14) + " الحمد لله")
        XCTAssertEqual(second, CountState(stage: 1, count: 1, total: 35, isFinished: false))
    }

    func testDailyContent() {
        for font in ["Amiri-Regular", "Amiri-Bold", "AmiriQuran-Regular"] { XCTAssertNotNil(UIFont(name: font, size: 20), font) }
        let content = DailyContent.shared
        XCTAssertEqual(content.names.count, 99)
        XCTAssertGreaterThan(content.verses.count, 30)
        XCTAssertNotEqual(content.verse(on: Date()), content.verse(on: Date().addingTimeInterval(86_400)))
        for verse in content.verses { XCTAssertFalse(verse.textEn.isEmpty || verse.surahEn.isEmpty, verse.ref) }
        for name in content.names {
            XCTAssertFalse([name.nameEn, name.callEn, name.meaningEn, name.effectEn, name.reflectionEn].contains(""), name.name)
            XCTAssertEqual(count(name.call, in: rep(name.call, 33)), 33, name.call)
        }
    }

    func testBreathing() {
        let plan = BreathingPlan()
        XCTAssertEqual(plan.moment(at: 1), .getReady)
        XCTAssertEqual(plan.moment(at: 3), .breathing(round: 0, phase: .inhale, second: 1, progress: 0))
        XCTAssertEqual(plan.moment(at: 9), .breathing(round: 0, phase: .hold, second: 3, progress: 0.5))
        XCTAssertEqual(plan.moment(at: 13), .breathing(round: 0, phase: .exhale, second: 3, progress: 0.5))
        XCTAssertEqual(plan.moment(at: 37), .breathing(round: 2, phase: .exhale, second: 3, progress: 0.5))
        XCTAssertEqual(plan.moment(at: 39), .finished)
        XCTAssertEqual((0..<40).map { plan.step(at: Double($0)) }.max(), 9)
    }

    func testSpokenCount() {
        XCTAssertEqual((1...100).filter { SpokenCount.isDue(from: $0 - 1, to: $0, every: 33) }, [33, 66, 99])
        XCTAssertTrue(SpokenCount.isDue(from: 9, to: 12, every: 10))
        XCTAssertFalse(SpokenCount.isDue(from: 10, to: 9, every: 10))
        XCTAssertFalse(SpokenCount.isDue(from: 9, to: 10, every: 0))
        XCTAssertEqual(SpokenCount.questionCount(in: "سبحان الله سبحان الله كم وصلت؟ سبحان الله"), 1)
        XCTAssertEqual(SpokenCount.questionCount(in: "كم وصلت سبحان الله كم باقي"), 2)
        XCTAssertEqual(SpokenCount.questionCount(in: "سبحان الله والحمد لله"), 0)
        XCTAssertEqual(count("سبحان الله", in: "سبحان الله كم وصلت سبحان الله"), 2)
    }

    func testCommands() {
        func check(_ text: String, _ phrase: String, _ target: Int?, line: UInt = #line) {
            XCTAssertEqual(CommandParser.parse(text), VoiceCommand(phrase: phrase, target: target, isExplicit: true), line: line)
        }
        check("ابيك تعد لي كم مره اقول \(ghuyub)", ghuyub, nil)
        check("عد لي سبحان الله ونبهني عند ١٠٠", "سبحان الله", 100)
        check("ابيك تعد لي كم مرة أقول أستغفر الله ونبهني لما أوصل ثلاثة وثلاثين", "أستغفر الله", 33)
        check("عد لي مية مرة سبحان الله", "سبحان الله", 100)
        check("احسب لي لا إله إلا الله خمسمية مرة", "لا إله إلا الله", 500)
        check("احسب لي سبحان الله ثلاثة وثلاثين مرة", "سبحان الله", 33)
        XCTAssertTrue(CommandParser.parse("ابي تسبيحة الزهراء").isZahra)
        XCTAssertFalse(CommandParser.parse("وين الملح").isExplicit)
    }

    /// People ask in their own words, so none of these uses the example shown in the app.
    func testAskingFreely() {
        func opens(_ text: String, _ title: String, _ target: Int? = nil, line: UInt = #line) {
            let command = CommandParser.parse(text)
            let match = DhikrMatcher.find(command.phrase, in: Dhikr.suggestions + Dhikr.starterCustom, whole: command.isExplicit)
            XCTAssertEqual(match?.dhikr.title, title, "\(text) → \(command)", line: line)
            XCTAssertEqual(command.target, target, text, line: line)
        }
        let long = "أستغفر الله ربي وأتوب إليه", salawat = "اللهم صلِّ على محمد وآل محمد"
        opens("استغفر الله", "أستغفر الله")
        opens("استغفر الله استغفر الله استغفر الله", "أستغفر الله")
        opens("استغفر الله ربي واتوب اليه", long)
        opens("سبحان الله سبحان الله", "سبحان الله")
        opens("سبحان الله وبحمده", "سبحان الله وبحمده")
        opens("اللهم صل على محمد", "اللهم صلِّ على محمد")
        opens("اللهم صل على محمد وال محمد", salawat)
        opens("ابي استغفر مية مرة", "أستغفر الله", 100)
        opens("أبي أستغفر ١٠٠ مرة", "أستغفر الله", 100)
        opens("ابي استغفر الله ميه مره", "أستغفر الله", 100)
        opens("يلا نستغفر", "أستغفر الله")
        opens("خلنا نسبح ثلاثة وثلاثين مرة", "سبحان الله", 33)
        opens("ابغى اسبح", "سبحان الله")
        opens("100 سبحان الله", "سبحان الله", 100)
        opens("سبحان الله 100مرة", "سبحان الله", 100)
        opens("سبحان الله مية", "سبحان الله", 100)
        opens("الحمد لله لين 50", "الحمد لله", 50)
        opens("هدفي الف لا اله الا الله", "لا إله إلا الله", 1000)
        opens("سبحان الله ونبهني عند 100", "سبحان الله", 100)
        opens("نبهني عند ١٠٠ سبحان الله", "سبحان الله", 100)
        opens("ابي اصلي على النبي ميه مره", salawat, 100)
        opens("ابدأ الصلاة على النبي", salawat)
        opens("احسبي لي استغفار لو سمحتي", "أستغفر الله")
        opens("عد لي سبحان الله وانا اطبخ", "سبحان الله")
        opens("بقول لا حول ولا قوة الا بالله", "لا حول ولا قوة إلا بالله")
        opens("ابي تسبيح", "سبحان الله")
        opens("انا لله وانا اليه راجعون", "إنا لله وإنا إليه راجعون")
        XCTAssertTrue(CommandParser.parse("شغل تسبيح الزهراء").isZahra)

        // Ordinary talk must not open anything, nor save a new dhikr.
        for talk in ["ابي ماي بارد من الثلاجه", "يلا نروح البيت", "وين الملح", "خلنا نطبخ رز", "حط الملح على الاكل", "ابي اصلي"] {
            let command = CommandParser.parse(talk)
            XCTAssertFalse(command.isExplicit, talk)
            XCTAssertNil(DhikrMatcher.find(command.phrase, in: Dhikr.suggestions, whole: false)?.dhikr.title, talk)
        }
    }
}
