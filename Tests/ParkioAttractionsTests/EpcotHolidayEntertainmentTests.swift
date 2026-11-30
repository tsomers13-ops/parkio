import XCTest

@testable import Parkio

final class EpcotHolidayEntertainmentTests: XCTestCase {

    private func section(_ title: String) throws -> HolidayShowSection {
        try XCTUnwrap(EpcotHolidayFestival.entertainment.first { $0.title == title }, "missing \(title)")
    }

    func testTheGroupsFromTheGuideAreAllThereWithTheFestivalExtrasLast() {
        XCTAssertEqual(EpcotHolidayFestival.entertainment.map(\.title), [
            "Candlelight Processional", "JOYFUL!", "Voices of Liberty as Dickens Carolers",
            "Holiday storytellers", "Meet Santa", "More to do at the festival",
        ])
    }

    func testCandlelightHasTheQueueNoteFromThePassport() throws {
        XCTAssertEqual(
            try section("Candlelight Processional").queueNote,
            "Dining package: enter the queue closest to Japan, no later than 15 minutes before showtime. Standby: enter the queue closest to Italy."
        )
        // The narrator note is still there too.
        XCTAssertEqual(try section("Candlelight Processional").note,
                       "Narrators can change. Check Disney's festival page the day before you go.")
    }

    func testMoreToDoAtTheFestivalHasTheFourExtras() throws {
        let more = try section("More to do at the festival")
        XCTAssertEqual(more.rows.map(\.label), [
            "Olaf's Holiday Tradition Expedition",
            "Living with the Land: Glimmering Greenhouses",
            "Celebration Countdown presented by Citizen",
            "Festive Fragrances presented by Scentsy",
        ])
        XCTAssertTrue(try XCTUnwrap(more.rows.first).text.contains("while supplies last"))
        XCTAssertTrue(more.rows[1].text.contains("My Disney Experience app"))
        XCTAssertTrue(more.rows[2].text.contains("CommuniCore Hall"))
        XCTAssertTrue(more.rows[3].text.contains("Imagination! Pavilion"))
    }

    func testTheExtrasAreNotShowsSoTheyHaveNoShowtimesOrStatus() throws {
        for row in try section("More to do at the festival").rows {
            XCTAssertTrue(EpcotHolidayShowtimes.showtimes(for: row).isEmpty, row.label)
            XCTAssertEqual(EpcotHolidayFestival.status(of: row, on: Date()), .upcoming)
        }
    }

    func testCandlelightHasAllFifteenNarratorRangesAsWritten() throws {
        let candlelight = try section("Candlelight Processional")
        XCTAssertEqual(candlelight.rows.count, 15)
        XCTAssertEqual(candlelight.rows.first, HolidayShowRow(label: "Nov. 27-28", text: "Jordan Fisher"))
        XCTAssertEqual(candlelight.rows[1], HolidayShowRow(label: "Nov. 29-Dec. 1", text: "Gary Sinise"))
        XCTAssertEqual(candlelight.rows.last, HolidayShowRow(label: "Dec. 28-30", text: "Eva Longoria"))
        XCTAssertEqual(candlelight.rowsHeading, "Narrators by date:")
        XCTAssertTrue(try XCTUnwrap(candlelight.intro).contains("4:45 p.m., 6:30 p.m., and 8 p.m. in the America Gardens Theatre"))
        XCTAssertEqual(candlelight.note, "Narrators can change. Check Disney's festival page the day before you go.")
    }

    func testJoyfulTimesAndLocationAsWritten() throws {
        let intro = try XCTUnwrap(try section("JOYFUL!").intro)
        XCTAssertTrue(intro.contains("Daily at CommuniCore Plaza Stage from November 27 to December 30, 2026, at 2 p.m., 3:05 p.m., 4:10 p.m., and 5:10 p.m."))
    }

    func testDickensCarolersTimesAsWritten() throws {
        let intro = try XCTUnwrap(try section("Voices of Liberty as Dickens Carolers").intro)
        XCTAssertTrue(intro.hasSuffix("at 11:30 a.m., 12:15 p.m., 1 p.m., 1:45 p.m., 2:30 p.m., 3:15 p.m., and 4 p.m."))
    }

    func testStorytellersHaveAllTenPavilionsWithTheirTimes() throws {
        let storytellers = try section("Holiday storytellers")
        XCTAssertEqual(storytellers.rows.count, 10)
        let mexico = try XCTUnwrap(storytellers.rows.first)
        XCTAssertEqual(mexico.label, "Mexico, Las Posadas Celebration (Sunday to Thursday, no shows Friday or Saturday)")
        XCTAssertEqual(mexico.text, "11:05 a.m., 12:00, 12:50, 2:35, 3:40, 5:15 p.m.")
        let china = try XCTUnwrap(storytellers.rows.first { $0.label.hasPrefix("China") })
        XCTAssertEqual(china.label, "China, Chinese Lion Dancer (daily through Dec 25)")
        XCTAssertEqual(china.text, "12:00, 1:00, 2:00, 3:00, 4:00 p.m.")
        let canada = try XCTUnwrap(storytellers.rows.last)
        XCTAssertEqual(canada.text, "3:25, 4:35, 5:35, 6:40, 7:40, 8:40 p.m.")
    }

    func testGermanyNoteIsKept() throws {
        XCTAssertEqual(
            try section("Holiday storytellers").note,
            "Germany's times are the November schedule. December times haven't been posted yet, but they're expected to be the same or similar."
        )
    }

    func testSantaAndGoofyAsWritten() throws {
        let santa = try section("Meet Santa")
        XCTAssertEqual(santa.rows, [
            HolidayShowRow(label: "Santa Claus in CommuniCore Hall",
                           text: "Daily through December 24 at 10 a.m., 11:30 a.m., 1 p.m., 2:30 p.m., and 4 p.m."),
            HolidayShowRow(label: "Goofy as Santa in The Odyssey Pavilion",
                           text: "Daily for the whole festival, through December 30, from 11:30 a.m. to 3:15 p.m. and from 4:10 p.m. to 6:45 p.m."),
        ])
    }

    func testEveryRowHasALabelAndText() {
        for section in EpcotHolidayFestival.entertainment {
            for row in section.rows {
                XCTAssertFalse(row.label.isEmpty)
                XCTAssertFalse(row.text.isEmpty)
            }
        }
    }

    /// The shows live on the festival screen, which is gated by the same
    /// cut-off as the food: gone from December 31.
    func testShowsShareTheDecember30CutOff() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let lastEvening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 23, minute: 59))!
        let nextDay = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31))!
        XCTAssertTrue(EpcotHolidayFestival.isActive(on: lastEvening))
        XCTAssertFalse(EpcotHolidayFestival.isActive(on: nextDay))
    }
}
