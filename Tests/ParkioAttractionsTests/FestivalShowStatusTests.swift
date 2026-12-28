import XCTest

@testable import Parkio

final class FestivalShowStatusTests: XCTestCase {

    private var orlando: Calendar { Festival.orlando }

    private func orlandoDate(_ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        orlando.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    private func narrator(_ name: String) throws -> FestivalShowRow {
        let candlelight = try XCTUnwrap(Festival.sample.entertainment.first {
            $0.title == "Candlelight Processional"
        })
        return try XCTUnwrap(candlelight.rows.first { $0.text == name }, "missing narrator \(name)")
    }

    private func show(_ labelPrefix: String) throws -> FestivalShowRow {
        try XCTUnwrap(
            Festival.sample.entertainment.flatMap(\.rows).first { $0.label.hasPrefix(labelPrefix) },
            "missing show \(labelPrefix)"
        )
    }

    // MARK: Narrators — middle of a range, last day, day after

    func testMiddleOfARange() throws {
        // Dec. 10-12 is Neil Patrick Harris; Dec 11 is the middle day.
        let date = orlandoDate(12, 11)
        XCTAssertEqual(try narrator("Neil Patrick Harris").status(on: date), .today)
        XCTAssertEqual(Festival.sample.headliner(on: date)?.row.text, "Neil Patrick Harris")
        // Earlier narrators are over, later ones are still to come.
        XCTAssertEqual(try narrator("Jason Kelce").status(on: date), .ended)
        XCTAssertEqual(try narrator("Jordan Fisher").status(on: date), .ended)
        XCTAssertEqual(try narrator("Josh Groban").status(on: date), .upcoming)
        XCTAssertEqual(try narrator("Eva Longoria").status(on: date), .upcoming)
    }

    func testLastDayOfARangeIsStillTonightAllDay() throws {
        for (hour, minute) in [(0, 0), (12, 0), (23, 59)] {
            let date = orlandoDate(12, 12, hour, minute)
            XCTAssertEqual(try narrator("Neil Patrick Harris").status(on: date), .today,
                           "Dec 12 \(hour):\(minute)")
            XCTAssertEqual(Festival.sample.headliner(on: date)?.row.text, "Neil Patrick Harris")
        }
    }

    func testDayAfterARangeTheNarratorIsEndedAndTheNextOneIsTonight() throws {
        for (hour, minute) in [(0, 0), (0, 1), (12, 0)] {
            let date = orlandoDate(12, 13, hour, minute)
            XCTAssertEqual(try narrator("Neil Patrick Harris").status(on: date), .ended,
                           "Dec 13 \(hour):\(minute)")
            XCTAssertEqual(try narrator("Josh Groban").status(on: date), .today)
            XCTAssertEqual(Festival.sample.headliner(on: date)?.row.text, "Josh Groban")
        }
    }

    func testFirstDayOfARangeIsTonight() throws {
        let date = orlandoDate(11, 29)
        XCTAssertEqual(try narrator("Gary Sinise").status(on: date), .today)
        XCTAssertEqual(try narrator("Jordan Fisher").status(on: date), .ended)
    }

    // MARK: Orlando time, not the phone's

    func testTheDayIsDecidedInOrlandoNotOnThePhone() throws {
        var pacific = Calendar(identifier: .gregorian)
        pacific.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        // 9:30 p.m. Pacific on Dec 12 is 12:30 a.m. on Dec 13 in Orlando.
        let lateInCalifornia = pacific.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 21, minute: 30))!
        XCTAssertEqual(Festival.sample.headliner(on: lateInCalifornia)?.row.text, "Josh Groban")

        // 11 p.m. Orlando on Dec 12 is still Neil Patrick Harris, even though it
        // is already Dec 13 in Greenwich.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let dec12LateOrlando = orlandoDate(12, 12, 23, 0)
        XCTAssertEqual(utc.component(.day, from: dec12LateOrlando), 13)
        XCTAssertEqual(Festival.sample.headliner(on: dec12LateOrlando)?.row.text, "Neil Patrick Harris")
    }

    // MARK: Ranges are complete

    func testEveryNarratorHasDatesAndTheRangesRunFromNov27ToDec30WithoutGaps() throws {
        let candlelight = try XCTUnwrap(Festival.sample.entertainment.first {
            $0.title == "Candlelight Processional"
        })
        XCTAssertEqual(candlelight.rows.count, 15)
        let ranges = try candlelight.rows.map {
            try XCTUnwrap($0.dates?.runs.first, "no dates for \($0.label)")
        }
        XCTAssertEqual(ranges.first?.lowerBound, FestivalDay(2026, 11, 27))
        XCTAssertEqual(ranges.last?.upperBound, FestivalDay(2026, 12, 30))
        for (previous, next) in zip(ranges, ranges.dropFirst()) {
            let dayAfter = orlando.date(byAdding: .day, value: 1, to: orlandoDate(previous.upperBound.month, previous.upperBound.day))!
            XCTAssertEqual(FestivalDay(orlandoDayOf: dayAfter), next.lowerBound, "gap after \(previous.upperBound)")
        }
    }

    func testExactlyOneNarratorIsTonightOnEveryFestivalDay() throws {
        let candlelight = try XCTUnwrap(Festival.sample.entertainment.first {
            $0.title == "Candlelight Processional"
        })
        var day = orlandoDate(11, 27)
        let lastDay = orlandoDate(12, 30)
        while day <= lastDay {
            let tonight = candlelight.rows.filter { $0.status(on: day) == .today }
            XCTAssertEqual(tonight.count, 1, "\(FestivalDay(orlandoDayOf: day))")
            day = orlando.date(byAdding: .day, value: 1, to: day)!
        }
    }

    func testNoTonightsNarratorAfterTheFestival() {
        XCTAssertNil(Festival.sample.headliner(on: orlandoDate(12, 31, 0, 0))?.row)
        XCTAssertNil(Festival.sample.headliner(on: orlandoDate(12, 31, 12))?.row)
    }

    // MARK: Shows that end early

    func testSantaClausIsOverAfterDecember24() throws {
        let santa = try show("Santa Claus in CommuniCore Hall")
        XCTAssertEqual(santa.status(on: orlandoDate(12, 24, 23, 59)), .upcoming)
        XCTAssertEqual(santa.status(on: orlandoDate(12, 25, 0, 0)), .ended)
        XCTAssertEqual(santa.status(on: orlandoDate(12, 28)), .ended)
        XCTAssertEqual(santa.status(on: orlandoDate(11, 29)), .upcoming)
    }

    func testChineseLionDancerIsOverAfterDecember25() throws {
        let dancer = try show("China, Chinese Lion Dancer")
        XCTAssertEqual(dancer.status(on: orlandoDate(12, 25, 23, 59)), .upcoming)
        XCTAssertEqual(dancer.status(on: orlandoDate(12, 26, 0, 0)), .ended)
    }

    func testGoofyAsSantaRunsToTheEndOfTheFestival() throws {
        let goofy = try show("Goofy as Santa")
        XCTAssertEqual(goofy.status(on: orlandoDate(12, 30, 23, 59)), .upcoming)
    }

    func testOtherStorytellersAreNeverMarkedEnded() throws {
        let storytellers = try XCTUnwrap(Festival.sample.entertainment.first { $0.title == "Holiday storytellers" })
        for row in storytellers.rows where !row.label.hasPrefix("China") {
            XCTAssertEqual(row.status(on: orlandoDate(12, 29)), .upcoming, row.label)
        }
    }

    func testTheGuideTextIsUntouched() throws {
        // Status is layered on top; the copied text is exactly as before.
        XCTAssertEqual(try show("Santa Claus in CommuniCore Hall").text,
                       "Daily through December 24 at 10 a.m., 11:30 a.m., 1 p.m., 2:30 p.m., and 4 p.m.")
        XCTAssertEqual(try show("China, Chinese Lion Dancer").label, "China, Chinese Lion Dancer (daily through Dec 25)")
    }

    // MARK: Performers on scattered nights

    /// Disney on Broadway pairs take turns: Jan 15, 17, 18, 21 … rather than a run of days.
    func testAPerformerOnScatteredNightsIsTonightOnlyOnThoseNights() {
        let row = FestivalShowRow(label: "Jan 15, 17-18 and 21", text: "A pair",
                                  dates: FestivalDates([
                                      FestivalDay(2027, 1, 15)...FestivalDay(2027, 1, 15),
                                      FestivalDay(2027, 1, 17)...FestivalDay(2027, 1, 18),
                                      FestivalDay(2027, 1, 21)...FestivalDay(2027, 1, 21),
                                  ]), isPerformer: true)
        func status(_ day: Int) -> FestivalShowStatus {
            row.status(on: orlando.date(from: DateComponents(year: 2027, month: 1, day: day, hour: 19))!)
        }
        XCTAssertEqual([14, 16, 19, 20].map(status), Array(repeating: .upcoming, count: 4))
        XCTAssertEqual([15, 17, 18, 21].map(status), Array(repeating: .today, count: 4))
        XCTAssertEqual(status(22), .ended)
        XCTAssertEqual(FestivalDates(days: [FestivalDay(2027, 1, 21), FestivalDay(2027, 1, 15)]).last, FestivalDay(2027, 1, 21))
    }
}
