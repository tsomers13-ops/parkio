import XCTest

@testable import Parkio

final class EpcotHolidayShowStatusTests: XCTestCase {

    private var orlando: Calendar { EpcotHolidayFestival.orlando }

    private func orlandoDate(_ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        orlando.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    private func narrator(_ name: String) throws -> HolidayShowRow {
        let candlelight = try XCTUnwrap(EpcotHolidayFestival.entertainment.first {
            $0.title == EpcotHolidayFestival.candlelightTitle
        })
        return try XCTUnwrap(candlelight.rows.first { $0.text == name }, "missing narrator \(name)")
    }

    private func show(_ labelPrefix: String) throws -> HolidayShowRow {
        try XCTUnwrap(
            EpcotHolidayFestival.entertainment.flatMap(\.rows).first { $0.label.hasPrefix(labelPrefix) },
            "missing show \(labelPrefix)"
        )
    }

    // MARK: Narrators — middle of a range, last day, day after

    func testMiddleOfARange() throws {
        // Dec. 10-12 is Neil Patrick Harris; Dec 11 is the middle day.
        let date = orlandoDate(12, 11)
        XCTAssertEqual(EpcotHolidayFestival.status(of: try narrator("Neil Patrick Harris"), on: date), .today)
        XCTAssertEqual(EpcotHolidayFestival.tonightsNarrator(on: date)?.text, "Neil Patrick Harris")
        // Earlier narrators are over, later ones are still to come.
        XCTAssertEqual(EpcotHolidayFestival.status(of: try narrator("Jason Kelce"), on: date), .ended)
        XCTAssertEqual(EpcotHolidayFestival.status(of: try narrator("Jordan Fisher"), on: date), .ended)
        XCTAssertEqual(EpcotHolidayFestival.status(of: try narrator("Josh Groban"), on: date), .upcoming)
        XCTAssertEqual(EpcotHolidayFestival.status(of: try narrator("Eva Longoria"), on: date), .upcoming)
    }

    func testLastDayOfARangeIsStillTonightAllDay() throws {
        for (hour, minute) in [(0, 0), (12, 0), (23, 59)] {
            let date = orlandoDate(12, 12, hour, minute)
            XCTAssertEqual(EpcotHolidayFestival.status(of: try narrator("Neil Patrick Harris"), on: date), .today,
                           "Dec 12 \(hour):\(minute)")
            XCTAssertEqual(EpcotHolidayFestival.tonightsNarrator(on: date)?.text, "Neil Patrick Harris")
        }
    }

    func testDayAfterARangeTheNarratorIsEndedAndTheNextOneIsTonight() throws {
        for (hour, minute) in [(0, 0), (0, 1), (12, 0)] {
            let date = orlandoDate(12, 13, hour, minute)
            XCTAssertEqual(EpcotHolidayFestival.status(of: try narrator("Neil Patrick Harris"), on: date), .ended,
                           "Dec 13 \(hour):\(minute)")
            XCTAssertEqual(EpcotHolidayFestival.status(of: try narrator("Josh Groban"), on: date), .today)
            XCTAssertEqual(EpcotHolidayFestival.tonightsNarrator(on: date)?.text, "Josh Groban")
        }
    }

    func testFirstDayOfARangeIsTonight() throws {
        let date = orlandoDate(11, 29)
        XCTAssertEqual(EpcotHolidayFestival.status(of: try narrator("Gary Sinise"), on: date), .today)
        XCTAssertEqual(EpcotHolidayFestival.status(of: try narrator("Jordan Fisher"), on: date), .ended)
    }

    // MARK: Orlando time, not the phone's

    func testTheDayIsDecidedInOrlandoNotOnThePhone() throws {
        var pacific = Calendar(identifier: .gregorian)
        pacific.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        // 9:30 p.m. Pacific on Dec 12 is 12:30 a.m. on Dec 13 in Orlando.
        let lateInCalifornia = pacific.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 21, minute: 30))!
        XCTAssertEqual(EpcotHolidayFestival.tonightsNarrator(on: lateInCalifornia)?.text, "Josh Groban")

        // 11 p.m. Orlando on Dec 12 is still Neil Patrick Harris, even though it
        // is already Dec 13 in Greenwich.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let dec12LateOrlando = orlandoDate(12, 12, 23, 0)
        XCTAssertEqual(utc.component(.day, from: dec12LateOrlando), 13)
        XCTAssertEqual(EpcotHolidayFestival.tonightsNarrator(on: dec12LateOrlando)?.text, "Neil Patrick Harris")
    }

    // MARK: Ranges are complete

    func testEveryNarratorHasDatesAndTheRangesRunFromNov27ToDec30WithoutGaps() throws {
        let candlelight = try XCTUnwrap(EpcotHolidayFestival.entertainment.first {
            $0.title == EpcotHolidayFestival.candlelightTitle
        })
        XCTAssertEqual(candlelight.rows.count, 15)
        let ranges = try candlelight.rows.map {
            try XCTUnwrap(EpcotHolidayFestival.narratorDays[$0.label], "no dates for \($0.label)")
        }
        XCTAssertEqual(ranges.first?.first, FestivalDay(11, 27))
        XCTAssertEqual(ranges.last?.last, FestivalDay(12, 30))
        for (previous, next) in zip(ranges, ranges.dropFirst()) {
            let dayAfter = orlando.date(byAdding: .day, value: 1, to: orlandoDate(previous.last.month, previous.last.day))!
            XCTAssertEqual(FestivalDay(orlandoDayOf: dayAfter), next.first, "gap after \(previous.last)")
        }
    }

    func testExactlyOneNarratorIsTonightOnEveryFestivalDay() throws {
        let candlelight = try XCTUnwrap(EpcotHolidayFestival.entertainment.first {
            $0.title == EpcotHolidayFestival.candlelightTitle
        })
        var day = orlandoDate(11, 27)
        let lastDay = orlandoDate(12, 30)
        while day <= lastDay {
            let tonight = candlelight.rows.filter { EpcotHolidayFestival.status(of: $0, on: day) == .today }
            XCTAssertEqual(tonight.count, 1, "\(FestivalDay(orlandoDayOf: day))")
            day = orlando.date(byAdding: .day, value: 1, to: day)!
        }
    }

    func testNoTonightsNarratorAfterTheFestival() {
        XCTAssertNil(EpcotHolidayFestival.tonightsNarrator(on: orlandoDate(12, 31, 0, 0)))
        XCTAssertNil(EpcotHolidayFestival.tonightsNarrator(on: orlandoDate(12, 31, 12)))
    }

    // MARK: Shows that end early

    func testSantaClausIsOverAfterDecember24() throws {
        let santa = try show("Santa Claus in CommuniCore Hall")
        XCTAssertEqual(EpcotHolidayFestival.status(of: santa, on: orlandoDate(12, 24, 23, 59)), .upcoming)
        XCTAssertEqual(EpcotHolidayFestival.status(of: santa, on: orlandoDate(12, 25, 0, 0)), .ended)
        XCTAssertEqual(EpcotHolidayFestival.status(of: santa, on: orlandoDate(12, 28)), .ended)
        XCTAssertEqual(EpcotHolidayFestival.status(of: santa, on: orlandoDate(11, 29)), .upcoming)
    }

    func testChineseLionDancerIsOverAfterDecember25() throws {
        let dancer = try show("China, Chinese Lion Dancer")
        XCTAssertEqual(EpcotHolidayFestival.status(of: dancer, on: orlandoDate(12, 25, 23, 59)), .upcoming)
        XCTAssertEqual(EpcotHolidayFestival.status(of: dancer, on: orlandoDate(12, 26, 0, 0)), .ended)
    }

    func testGoofyAsSantaRunsToTheEndOfTheFestival() throws {
        let goofy = try show("Goofy as Santa")
        XCTAssertEqual(EpcotHolidayFestival.status(of: goofy, on: orlandoDate(12, 30, 23, 59)), .upcoming)
    }

    func testOtherStorytellersAreNeverMarkedEnded() throws {
        let storytellers = try XCTUnwrap(EpcotHolidayFestival.entertainment.first { $0.title == "Holiday storytellers" })
        for row in storytellers.rows where !row.label.hasPrefix("China") {
            XCTAssertEqual(EpcotHolidayFestival.status(of: row, on: orlandoDate(12, 29)), .upcoming, row.label)
        }
    }

    func testTheGuideTextIsUntouched() throws {
        // Status is layered on top; the copied text is exactly as before.
        XCTAssertEqual(try show("Santa Claus in CommuniCore Hall").text,
                       "Daily through December 24 at 10 a.m., 11:30 a.m., 1 p.m., 2:30 p.m., and 4 p.m.")
        XCTAssertEqual(try show("China, Chinese Lion Dancer").label, "China, Chinese Lion Dancer (daily through Dec 25)")
    }
}
