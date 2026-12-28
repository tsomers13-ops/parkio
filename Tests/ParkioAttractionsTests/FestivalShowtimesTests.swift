import XCTest

@testable import Parkio

@MainActor
final class FestivalShowtimesTests: XCTestCase {

    private func labels(_ times: [FestivalShowtime]) -> [String] { times.map(\.label) }

    private func section(_ title: String) throws -> FestivalShowSection {
        try XCTUnwrap(Festival.sample.entertainment.first { $0.title == title }, title)
    }

    private func row(_ labelPrefix: String) throws -> FestivalShowRow {
        try XCTUnwrap(Festival.sample.entertainment.flatMap(\.rows).first { $0.label.hasPrefix(labelPrefix) },
                      labelPrefix)
    }

    private func orlando(_ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        Festival.orlando.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func tempStore() -> MyDayStore {
        MyDayStore(saveURL: FileManager.default.temporaryDirectory
            .appending(path: "MyDayTests-\(UUID().uuidString).json"))
    }

    // MARK: Parsing

    func testCandlelightTimes() throws {
        XCTAssertEqual(labels(FestivalShowtimes.showtimes(for: try section("Candlelight Processional"))),
                       ["4:45 PM", "6:30 PM", "8:00 PM"])
    }

    func testJoyfulTimes() throws {
        XCTAssertEqual(labels(FestivalShowtimes.showtimes(for: try section("JOYFUL!"))),
                       ["2:00 PM", "3:05 PM", "4:10 PM", "5:10 PM"])
    }

    func testDickensCarolerTimes() throws {
        XCTAssertEqual(
            labels(FestivalShowtimes.showtimes(for: try section("Voices of Liberty as Dickens Carolers"))),
            ["11:30 AM", "12:15 PM", "1:00 PM", "1:45 PM", "2:30 PM", "3:15 PM", "4:00 PM"]
        )
    }

    func testStorytellerWithUnwrittenMeridiemsResolvesAroundNoon() throws {
        XCTAssertEqual(labels(FestivalShowtimes.showtimes(for: try row("Mexico"))),
                       ["11:05 AM", "12:00 PM", "12:50 PM", "2:35 PM", "3:40 PM", "5:15 PM"])
        XCTAssertEqual(try XCTUnwrap(FestivalShowtimes.showtimes(for: try row("France, P")).first).label, "10:00 AM")
        XCTAssertEqual(labels(FestivalShowtimes.showtimes(for: try row("China"))),
                       ["12:00 PM", "1:00 PM", "2:00 PM", "3:00 PM", "4:00 PM"])
        XCTAssertEqual(try XCTUnwrap(FestivalShowtimes.showtimes(for: try row("Germany")).first).label, "12:40 PM")
        XCTAssertEqual(labels(FestivalShowtimes.showtimes(for: try row("Canada"))),
                       ["3:25 PM", "4:35 PM", "5:35 PM", "6:40 PM", "7:40 PM", "8:40 PM"])
    }

    func testEveryStorytellerHasAsManyShowtimesAsTheGuideListsAndTheyAscend() throws {
        let storytellers = try section("Holiday storytellers")
        for row in storytellers.rows {
            let times = FestivalShowtimes.showtimes(for: row)
            XCTAssertEqual(times.count, row.text.components(separatedBy: ", ").count, row.label)
            let minutes = times.map { $0.hour * 60 + $0.minute }
            XCTAssertEqual(minutes, minutes.sorted(), "\(row.label) is not in order")
            XCTAssertEqual(Set(minutes).count, minutes.count, row.label)
        }
    }

    func testSantaClausTimes() throws {
        XCTAssertEqual(labels(FestivalShowtimes.showtimes(for: try row("Santa Claus"))),
                       ["10:00 AM", "11:30 AM", "1:00 PM", "2:30 PM", "4:00 PM"])
    }

    func testGoofyAsSantaWindowsStartAtTheirFirstTime() throws {
        let windows = FestivalShowtimes.showtimes(for: try row("Goofy as Santa"))
        XCTAssertEqual(labels(windows), ["11:30 AM – 3:15 PM", "4:10 PM – 6:45 PM"])
        XCTAssertEqual(windows.map { [$0.hour, $0.minute] }, [[11, 30], [16, 10]])
    }

    func testNarratorRowsAreNotShows() throws {
        let candlelight = try section("Candlelight Processional")
        for narrator in candlelight.rows {
            XCTAssertTrue(FestivalShowtimes.showtimes(for: narrator).isEmpty, narrator.label)
        }
    }

    // MARK: Building My Day items

    func testShowItemIsScheduledAtTheShowtimeOnOrlandoTime() throws {
        let time = try XCTUnwrap(FestivalShowtimes.showtimes(for: try row("Santa Claus")).first)
        let item = FestivalShowtimes.showItem(title: "Santa Claus in CommuniCore Hall", location: "CommuniCore Hall", detail: nil, time: time, in: .sample, on: orlando(12, 5))
        XCTAssertEqual(item.type, .show)
        XCTAssertEqual(item.parkId, "epcot")
        let parts = Festival.orlando.dateComponents([.month, .day, .hour, .minute],
                                                                from: try XCTUnwrap(item.scheduledTime))
        XCTAssertEqual([parts.month, parts.day, parts.hour, parts.minute], [12, 5, 10, 0])
        XCTAssertNotNil(item.festivalKey)
    }

    func testBoothItemIsAFoodItemWithoutATime() throws {
        let booth = try XCTUnwrap(Festival.sample.booths.first { $0.name == "Bavaria Holiday Kitchen" })
        let item = FestivalShowtimes.boothItem(booth, in: .sample)
        XCTAssertEqual(item.type, .food)
        XCTAssertEqual(item.title, "Bavaria Holiday Kitchen")
        XCTAssertNil(item.scheduledTime)
        XCTAssertEqual(item.festivalKey, "festival:epcot-festival-of-the-holidays-2026:booth:" + booth.id)
    }

    // MARK: Store

    func testTheSameShowtimeIsNotAddedTwice() throws {
        let store = tempStore()
        let time = try XCTUnwrap(FestivalShowtimes.showtimes(for: try row("Santa Claus")).first)
        let item = FestivalShowtimes.showItem(title: "Santa Claus in CommuniCore Hall", location: nil, detail: nil, time: time, in: .sample, on: orlando(12, 5))
        XCTAssertTrue(store.addFestivalItem(item, now: orlando(12, 5)))
        XCTAssertFalse(store.addFestivalItem(item, now: orlando(12, 5)))
        XCTAssertEqual(store.items.count, 1)
        // A different showtime of the same show is a different item.
        let later = try XCTUnwrap(FestivalShowtimes.showtimes(for: try row("Santa Claus")).last)
        XCTAssertTrue(store.addFestivalItem(
            FestivalShowtimes.showItem(title: "Santa Claus in CommuniCore Hall", location: nil, detail: nil, time: later, in: .sample, on: orlando(12, 5)),
            now: orlando(12, 5)))
        XCTAssertEqual(store.items.count, 2)
    }

    func testFestivalItemsCanBeRemoved() throws {
        let store = tempStore()
        let booth = try XCTUnwrap(Festival.sample.booths.first)
        store.addFestivalItem(FestivalShowtimes.boothItem(booth, in: .sample), now: orlando(12, 5))
        XCTAssertTrue(store.containsFestivalItem(FestivalShowtimes.boothKey(booth, in: .sample)))
        store.removeFestivalItem(FestivalShowtimes.boothKey(booth, in: .sample))
        XCTAssertTrue(store.items.isEmpty)
    }

    func testNothingCanBeAddedAfterDecember30() throws {
        let store = tempStore()
        let booth = try XCTUnwrap(Festival.sample.booths.first)
        XCTAssertTrue(store.addFestivalItem(FestivalShowtimes.boothItem(booth, in: .sample), now: orlando(12, 30, 23)))
        store.clearAll()
        XCTAssertFalse(store.addFestivalItem(FestivalShowtimes.boothItem(booth, in: .sample), now: orlando(12, 31, 0)))
        XCTAssertTrue(store.items.isEmpty)
    }

    func testFestivalItemsAreDroppedAfterDecember30ButOtherItemsStay() throws {
        let store = tempStore()
        let booth = try XCTUnwrap(Festival.sample.booths.first)
        store.add(MyDayItem(title: "Space Mountain", type: .ride))
        store.addFestivalItem(FestivalShowtimes.boothItem(booth, in: .sample), now: orlando(12, 20))

        store.pruneFestivalItems(now: orlando(12, 30, 23))      // still the festival
        XCTAssertEqual(store.items.count, 2)

        store.pruneFestivalItems(now: orlando(12, 31, 0))        // Orlando midnight
        XCTAssertEqual(store.items.map(\.title), ["Space Mountain"])
    }

    func testKeysNameTheirFestivalAndOldKeysBelongToTheHolidays() throws {
        let time = FestivalShowtime(hour: 20, minute: 0, label: "8:00 PM")
        let booth = try XCTUnwrap(Festival.sample.booths.first)
        let holidays = EpcotHolidays2026.festivalID
        XCTAssertEqual(FestivalShowtimes.festivalID(forKey: FestivalShowtimes.showKey("JOYFUL!", time, in: .sample)), holidays)
        XCTAssertEqual(FestivalShowtimes.festivalID(forKey: FestivalShowtimes.boothKey(booth, in: .epcotArts2027)),
                       "epcot-festival-of-the-arts-2027")
        // Saved by 1.0.9 and earlier.
        XCTAssertEqual(FestivalShowtimes.festivalID(forKey: "festival:show:JOYFUL!|20:0"), holidays)
        XCTAssertEqual(FestivalShowtimes.festivalID(forKey: "festival:booth:Bavaria"), holidays)
        XCTAssertNil(FestivalShowtimes.festivalID(forKey: "showtime:epcot:1"))
    }

    /// Items saved by the App Store version leave Today after Dec 30 like new ones, and
    /// nothing else on the list goes with them.
    func testItemsSavedByVersion109LeaveTodayOnceTheHolidaysAreOver() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "MyDayTests-\(UUID().uuidString).json")
        var old = MyDayItem(title: "Bavaria", type: .food)
        old.festivalKey = "festival:booth:Bavaria"
        let ride = MyDayItem(title: "Soarin'", type: .ride)
        try JSONEncoder().encode([old, ride]).write(to: url)

        let store = MyDayStore(saveURL: url)          // prunes for the real date as it loads
        store.pruneFestivalItems(now: orlando(12, 31, 0))
        XCTAssertEqual(store.items.map(\.title), ["Soarin'"])
    }

    /// The end of one festival never touches another festival's items.
    func testAnItemOfAFestivalStillOnStays() throws {
        let store = tempStore()
        var arts = MyDayItem(title: "A Food Studio", type: .food)
        arts.festivalKey = "festival:epcot-festival-of-the-arts-2027:booth:arts27-x"
        store.add(arts)
        let january = Festival.orlando.date(from: DateComponents(year: 2027, month: 1, day: 20, hour: 12))!
        store.pruneFestivalItems(now: january)
        XCTAssertEqual(store.items.count, 1)
        let march = Festival.orlando.date(from: DateComponents(year: 2027, month: 3, day: 2, hour: 0))!
        store.pruneFestivalItems(now: march)
        XCTAssertTrue(store.items.isEmpty)
    }

    /// A day planned by date keeps its record, festival items included.
    func testAPlannedDayKeepsItsFestivalItems() throws {
        let store = tempStore()
        store.addDay(PlanDay(key: "2026-12-29", parkId: "epcot"))
        var item = FestivalShowtimes.boothItem(try XCTUnwrap(Festival.sample.booths.first), in: .sample)
        item.planDay = "2026-12-29"
        store.add(item, on: "2026-12-29")
        store.pruneFestivalItems(now: orlando(12, 31, 0))
        XCTAssertEqual(store.allItems.filter { $0.festivalKey != nil }.count, 1)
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
