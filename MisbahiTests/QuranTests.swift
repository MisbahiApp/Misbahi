import CryptoKit
import XCTest
@testable import Misbahi

final class QuranTests: XCTestCase {
    private func quran() throws -> Quran { try XCTUnwrap(Quran.shared) }

    func testTextIsCompleteAndUntouched() throws {
        let q = try quran()
        XCTAssertEqual(q.verses.count, 6236)
        XCTAssertEqual(q.surahs.count, 114)
        XCTAssertFalse(q.verses.contains(""))
        let hash = SHA256.hash(data: Data(q.verses.joined(separator: "\n").utf8)).map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(hash, "5c704585f250a4a6cdff4312d316de13959dca45f01ea7e67b8f22e156721244")
    }

    func testJuzStarts() throws {
        let q = try quran()
        let expected = "1:1 2:142 2:253 3:93 4:24 4:148 5:82 6:111 7:88 8:41 9:93 11:6 12:53 15:1 17:1 18:75 21:1 23:1 25:21 27:56 29:46 33:31 36:28 39:32 41:47 46:1 51:31 58:1 67:1 78:1"
        let found = (1...30).map { juz -> String in
            let i = q.index.firstIndex(.juz, juz) ?? 0
            return "\(q.surah(at: i).id):\(q.number(at: i))"
        }
        XCTAssertEqual(found.joined(separator: " "), expected)
    }

    func testEveryPlanCoversTheWholeQuranOnce() throws {
        let q = try quran()
        let plans: [(WirdPlan.Unit, Int, Int)] = [(.hizb, 1, 60), (.juz, 1, 30), (.surah, 1, 114), (.page, 1, 604), (.page, 21, 29), (.quarter, 3, 80), (.juz, 2, 15)]
        for (unit, amount, days) in plans {
            let plan = WirdPlan(unit: unit, amount: amount)
            XCTAssertEqual(WirdEngine.daysToFinish(plan, from: 0, in: q.index), days, "\(unit) \(amount)")
            var progress = WirdProgress()
            var next = 0
            var count = 0
            while progress.completions == 0 {
                let portion = WirdEngine.portion(plan, from: progress.position, in: q.index)
                XCTAssertEqual(portion.lowerBound, next, "\(unit) leaves no gap")
                next = portion.upperBound + 1
                count += 1
                progress = WirdEngine.finish(portion, day: "d\(count)", progress: progress, in: q.index)
            }
            XCTAssertEqual(next, 6236)
            XCTAssertEqual(count, days, "\(unit) \(amount)")
            XCTAssertEqual(progress.position, 0)
            XCTAssertEqual(progress.daysDone, days)
        }
    }

    func testReadingMoreOnTheSameDayCountsOneDay() throws {
        let q = try quran()
        let plan = WirdPlan(unit: .hizb, amount: 1)
        var progress = WirdProgress()
        for _ in 0..<2 {
            progress = WirdEngine.finish(WirdEngine.portion(plan, from: progress.position, in: q.index), day: "today", progress: progress, in: q.index)
        }
        XCTAssertEqual(progress.daysDone, 1)
        XCTAssertEqual(q.index.group(.hizb, of: progress.position), 3)
    }

    func testPages() throws {
        let q = try quran()
        XCTAssertEqual((1...604).reduce(0) { $0 + q.verses(onPage: $1).count }, 6236)
        XCTAssertEqual(q.verses(onPage: 1), 0..<7)
        XCTAssertEqual(q.verses(onPage: 604).count, 15)
    }
}
