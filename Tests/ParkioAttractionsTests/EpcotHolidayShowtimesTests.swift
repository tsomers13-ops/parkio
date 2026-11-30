import XCTest

@testable import Parkio

@MainActor
final class EpcotHolidayShowtimesTests: XCTestCase {

    private func labels(_ times: [HolidayShowtime]) -> [String] { times.map(\.label) }

    private func section(_ title: String) throws -> HolidayShowSection {
        try XCTUnwrap(EpcotHolidayFestival.entertainment.first { $0.title == title }, title)
    }

    private func row(_ labelPrefix: String) throws -> HolidayShowRow {
        try XCTUnwrap(EpcotHolidayFestival.entertainment.flatMap(\.rows).first { $0.label.hasPrefix(labelPrefix) },
                      labelPrefix)
    }

    private func orlando(_ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        EpcotHolidayFestival.orlando.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func tempStore() -> MyDayStore {
        MyDayStore(saveURL: FileManager.default.temporaryDirectory
            .appending(path: "MyDayTests-\(UUID().uuidString).json"))
    }

    // MARK: Parsing

    func testCandlelightTimes() throws {
        XCTAssertEqual(labels(EpcotHolidayShowtimes.showtimes(for: try section("Candlelight Processional"))),
                       ["4:45 PM", "6:30 PM", "8:00 PM"])
    }

    func testJoyfulTimes() throws {
        XCTAssertEqual(labels(EpcotHolidayShowtimes.showtimes(for: try section("JOYFUL!"))),
                       ["2:00 PM", "3:05 PM", "4:10 PM", "5:10 PM"])
    }

    func testDickensCarolerTimes() throws {
        XCTAssertEqual(
            labels(EpcotHolidayShowtimes.showtimes(for: try section("Voices of Liberty as Dickens Carolers"))),
            ["11:30 AM", "12:15 PM", "1:00 PM", "1:45 PM", "2:30 PM", "3:15 PM", "4:00 PM"]
        )
    }

    func testStorytellerWithUnwrittenMeridiemsResolvesAroundNoon() throws {
        XCTAssertEqual(labels(EpcotHolidayShowtimes.showtimes(for: try row("Mexico"))),
                       ["11:05 AM", "12:00 PM", "12:50 PM", "2:35 PM", "3:40 PM", "5:15 PM"])
        XCTAssertEqual(try XCTUnwrap(EpcotHolidayShowtimes.showtimes(for: try row("France, P")).first).label, "10:00 AM")
        XCTAssertEqual(labels(EpcotHolidayShowtimes.showtimes(for: try row("China"))),
                       ["12:00 PM", "1:00 PM", "2:00 PM", "3:00 PM", "4:00 PM"])
        XCTAssertEqual(try XCTUnwrap(EpcotHolidayShowtimes.showtimes(for: try row("Germany")).first).label, "12:40 PM")
        XCTAssertEqual(labels(EpcotHolidayShowtimes.showtimes(for: try row("Canada"))),
                       ["3:25 PM", "4:35 PM", "5:35 PM", "6:40 PM", "7:40 PM", "8:40 PM"])
    }

    func testEveryStorytellerHasAsManyShowtimesAsTheGuideListsAndTheyAscend() throws {
        let storytellers = try section("Holiday storytellers")
        for row in storytellers.rows {
            let times = EpcotHolidayShowtimes.showtimes(for: row)
            XCTAssertEqual(times.count, row.text.components(separatedBy: ", ").count, row.label)
            let minutes = times.map { $0.hour * 60 + $0.minute }
            XCTAssertEqual(minutes, minutes.sorted(), "\(row.label) is not in order")
            XCTAssertEqual(Set(minutes).count, minutes.count, row.label)
        }
    }

    func testSantaClausTimes() throws {
        XCTAssertEqual(labels(EpcotHolidayShowtimes.showtimes(for: try row("Santa Claus"))),
                       ["10:00 AM", "11:30 AM", "1:00 PM", "2:30 PM", "4:00 PM"])
    }

    func testGoofyAsSantaWindowsStartAtTheirFirstTime() throws {
        let windows = EpcotHolidayShowtimes.showtimes(for: try row("Goofy as Santa"))
        XCTAssertEqual(labels(windows), ["11:30 AM – 3:15 PM", "4:10 PM – 6:45 PM"])
        XCTAssertEqual(windows.map { [$0.hour, $0.minute] }, [[11, 30], [16, 10]])
    }

    func testNarratorRowsAreNotShows() throws {
        let candlelight = try section("Candlelight Processional")
        for narrator in candlelight.rows {
            XCTAssertTrue(EpcotHolidayShowtimes.showtimes(for: narrator).isEmpty, narrator.label)
        }
    }

    // MARK: Building My Day items

    func testShowItemIsScheduledAtTheShowtimeOnOrlandoTime() throws {
        let time = try XCTUnwrap(EpcotHolidayShowtimes.showtimes(for: try row("Santa Claus")).first)
        let item = EpcotHolidayShowtimes.showItem(
            title: "Santa Claus in CommuniCore Hall", location: "CommuniCore Hall",
            detail: nil, time: time, on: orlando(12, 5)
        )
        XCTAssertEqual(item.type, .show)
        XCTAssertEqual(item.parkId, "epcot")
        let parts = EpcotHolidayFestival.orlando.dateComponents([.month, .day, .hour, .minute],
                                                                from: try XCTUnwrap(item.scheduledTime))
        XCTAssertEqual([parts.month, parts.day, parts.hour, parts.minute], [12, 5, 10, 0])
        XCTAssertNotNil(item.festivalKey)
    }

    func testBoothItemIsAFoodItemWithoutATime() throws {
        let booth = try XCTUnwrap(EpcotHolidayFestival.booths.first { $0.name == "Bavaria Holiday Kitchen" })
        let item = EpcotHolidayShowtimes.boothItem(booth)
        XCTAssertEqual(item.type, .food)
        XCTAssertEqual(item.title, "Bavaria Holiday Kitchen")
        XCTAssertNil(item.scheduledTime)
        XCTAssertEqual(item.festivalKey, "festival:booth:" + booth.id)
    }

    // MARK: Store

    func testTheSameShowtimeIsNotAddedTwice() throws {
        let store = tempStore()
        let time = try XCTUnwrap(EpcotHolidayShowtimes.showtimes(for: try row("Santa Claus")).first)
        let item = EpcotHolidayShowtimes.showItem(title: "Santa Claus in CommuniCore Hall",
                                                  location: nil, detail: nil, time: time, on: orlando(12, 5))
        XCTAssertTrue(store.addFestivalItem(item, now: orlando(12, 5)))
        XCTAssertFalse(store.addFestivalItem(item, now: orlando(12, 5)))
        XCTAssertEqual(store.items.count, 1)
        // A different showtime of the same show is a different item.
        let later = try XCTUnwrap(EpcotHolidayShowtimes.showtimes(for: try row("Santa Claus")).last)
        XCTAssertTrue(store.addFestivalItem(
            EpcotHolidayShowtimes.showItem(title: "Santa Claus in CommuniCore Hall",
                                           location: nil, detail: nil, time: later, on: orlando(12, 5)),
            now: orlando(12, 5)))
        XCTAssertEqual(store.items.count, 2)
    }

    func testFestivalItemsCanBeRemoved() throws {
        let store = tempStore()
        let booth = try XCTUnwrap(EpcotHolidayFestival.booths.first)
        store.addFestivalItem(EpcotHolidayShowtimes.boothItem(booth), now: orlando(12, 5))
        XCTAssertTrue(store.containsFestivalItem(EpcotHolidayShowtimes.boothKey(booth)))
        store.removeFestivalItem(EpcotHolidayShowtimes.boothKey(booth))
        XCTAssertTrue(store.items.isEmpty)
    }

    func testNothingCanBeAddedAfterDecember30() throws {
        let store = tempStore()
        let booth = try XCTUnwrap(EpcotHolidayFestival.booths.first)
        XCTAssertTrue(store.addFestivalItem(EpcotHolidayShowtimes.boothItem(booth), now: orlando(12, 30, 23)))
        store.clearAll()
        XCTAssertFalse(store.addFestivalItem(EpcotHolidayShowtimes.boothItem(booth), now: orlando(12, 31, 0)))
        XCTAssertTrue(store.items.isEmpty)
    }

    func testFestivalItemsAreDroppedAfterDecember30ButOtherItemsStay() throws {
        let store = tempStore()
        let booth = try XCTUnwrap(EpcotHolidayFestival.booths.first)
        store.add(MyDayItem(title: "Space Mountain", type: .ride))
        store.addFestivalItem(EpcotHolidayShowtimes.boothItem(booth), now: orlando(12, 20))

        store.pruneFestivalItems(now: orlando(12, 30, 23))      // still the festival
        XCTAssertEqual(store.items.count, 2)

        store.pruneFestivalItems(now: orlando(12, 31, 0))        // Orlando midnight
        XCTAssertEqual(store.items.map(\.title), ["Space Mountain"])
    }

    func testFestivalItemsSurviveALoadDuringTheFestival() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "MyDayTests-\(UUID().uuidString).json")
        var festival = MyDayItem(title: "Bavaria", type: .food)
        festival.festivalKey = "festival:booth:Bavaria"
        let ride = MyDayItem(title: "Soarin'", type: .ride)
        try JSONEncoder().encode([festival, ride]).write(to: url)

        // Today (Nov 29 2026) the festival is on: both survive a load.
        XCTAssertEqual(MyDayStore(saveURL: url).items.count, 2)
    }

    func testItemsSavedBeforeFestivalKeysExistedStillDecode() throws {
        let json = """
        [{"id":"\(UUID().uuidString)","title":"Space Mountain","type":"ride","isChecked":false,
          "addedAt":0}]
        """
        let items = try JSONDecoder().decode([MyDayItem].self, from: Data(json.utf8))
        XCTAssertEqual(items.first?.title, "Space Mountain")
        XCTAssertNil(items.first?.festivalKey)
    }
}
