// ShowtimeMyDayTests.swift — adding a show from "Showtimes today" to My Day.

import XCTest
@testable import Parkio

@MainActor
final class ShowtimeMyDayTests: XCTestCase {

    private var url: URL!

    override func setUp() {
        super.setUp()
        url = FileManager.default.temporaryDirectory.appending(path: "MyDay-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: url)
        super.tearDown()
    }

    /// A fixed December afternoon in Orlando.
    private let day = Date(timeIntervalSince1970: 1_796_000_000)
    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        EpcotHolidayShowtimes.date(for: HolidayShowtime(hour: hour, minute: minute, label: ""), on: day)!
    }

    private func entry(_ name: String, id: String = "evt-1", meet: Bool = false, times: [Date]) -> LiveShowEntry {
        LiveShowEntry(id: id, name: name, isMeet: meet, times: times,
                      labels: times.map { LiveShowtimes.label($0, in: LiveShowtimes.timeZone(for: .epcot)) })
    }

    // MARK: Item

    func testAMatchingShowGetsItsLandAndStableID() throws {
        let t = at(20)
        let item = ShowtimeMyDay.item(for: entry("Luminous The Symphony of Us", times: [t]), at: t, park: .epcot)
        XCTAssertEqual(item.title, "Luminous The Symphony of Us")
        XCTAssertEqual(item.type, .show)
        XCTAssertEqual(item.parkId, "epcot")
        XCTAssertEqual(item.land, "World Showcase")
        XCTAssertEqual(item.rideId, "EPCOT|World Showcase|Luminous The Symphony of Us")
        XCTAssertEqual(item.scheduledTime, t)
        XCTAssertNil(item.detail)
        XCTAssertNotNil(item.showtimeKey)
        XCTAssertNil(item.festivalKey)
    }

    func testAMatchIgnoresCaseAndPunctuationAndAliases() {
        XCTAssertNotNil(ShowtimeMyDay.attraction(named: "LUMINOUS: The Symphony of Us!", in: .epcot))
        XCTAssertEqual(ShowtimeMyDay.attraction(named: "Country Bear Musical Jamboree", in: .magicKingdom)?.name,
                       "Country Bear Jamboree")
    }

    func testAShowThatMatchesNothingKeepsLandAndRideIdNil() {
        let t = at(19)
        let item = ShowtimeMyDay.item(for: entry("Candlelight Processional", times: [t]), at: t, park: .epcot)
        XCTAssertNil(item.land)
        XCTAssertNil(item.rideId)
        XCTAssertEqual(item.parkId, "epcot")
    }

    func testTheNameIsOnlyMatchedWithinItsOwnPark() {
        XCTAssertNil(ShowtimeMyDay.attraction(named: "Luminous The Symphony of Us", in: .magicKingdom))
    }

    func testAMeetIsACharacterItem() {
        let t = at(11)
        let item = ShowtimeMyDay.item(for: entry("See Santa Claus", meet: true, times: [t]), at: t, park: .epcot)
        XCTAssertEqual(item.type, .character)
    }

    func testTheKeyNamesTheParkTheEntryAndTheTime() {
        let t = at(20)
        let key = ShowtimeMyDay.key(park: .epcot, entryID: "evt-1", time: t)
        XCTAssertTrue(key.hasPrefix("showtime:EPCOT:evt-1:20"), key)
        XCTAssertNotEqual(key, ShowtimeMyDay.key(park: .epcot, entryID: "evt-1", time: at(21)))
        XCTAssertNotEqual(key, ShowtimeMyDay.key(park: .magicKingdom, entryID: "evt-1", time: t))
    }

    // MARK: Store

    func testAddingOnceThenAgainReturnsFalseAndKeepsOneItem() {
        let store = MyDayStore(saveURL: url)
        let t = at(20)
        let item = ShowtimeMyDay.item(for: entry("Luminous The Symphony of Us", times: [t]), at: t, park: .epcot)
        XCTAssertTrue(store.addShowtime(item))
        XCTAssertFalse(store.addShowtime(ShowtimeMyDay.item(for: entry("Luminous The Symphony of Us", times: [t]), at: t, park: .epcot)))
        XCTAssertEqual(store.items.count, 1)
        XCTAssertTrue(store.containsShowtime(item))
    }

    func testTwoTimesOfTheSameShowAreTwoItems() {
        let store = MyDayStore(saveURL: url)
        let e = entry("Luminous The Symphony of Us", times: [at(19), at(21)])
        XCTAssertTrue(store.addShowtime(ShowtimeMyDay.item(for: e, at: at(19), park: .epcot)))
        XCTAssertTrue(store.addShowtime(ShowtimeMyDay.item(for: e, at: at(21), park: .epcot)))
        XCTAssertEqual(store.items.count, 2)
    }

    func testRemoveTakesItOffAndItCanBeAddedAgain() {
        let store = MyDayStore(saveURL: url)
        let t = at(20)
        let item = ShowtimeMyDay.item(for: entry("Luminous The Symphony of Us", times: [t]), at: t, park: .epcot)
        store.addShowtime(item)
        store.removeShowtime(item)
        XCTAssertTrue(store.items.isEmpty)
        XCTAssertFalse(store.containsShowtime(item))
        XCTAssertTrue(store.addShowtime(item))
    }

    func testAFestivalShowAtTheSameTitleAndTimeCountsAsAddedAndIsNotDuplicated() {
        let store = MyDayStore(saveURL: url)
        let time = HolidayShowtime(hour: 20, minute: 0, label: "8:00 PM")
        var festival = EpcotHolidayShowtimes.showItem(title: "JOYFUL!", location: nil, detail: nil, time: time, on: day)
        festival.festivalKey = EpcotHolidayShowtimes.showKey("JOYFUL!", time)
        store.add(festival)   // as if added from the festival screen

        let live = ShowtimeMyDay.item(for: entry("joyful!", times: [at(20)]), at: at(20), park: .epcot)
        XCTAssertTrue(store.containsShowtime(live), "title is compared case-insensitively")
        XCTAssertFalse(store.addShowtime(live))
        XCTAssertEqual(store.items.count, 1)

        // Tapping the checked time takes the festival item off too.
        store.removeShowtime(live)
        XCTAssertTrue(store.items.isEmpty)
    }

    func testADifferentTimeOrTitleIsNotTreatedAsAdded() {
        let store = MyDayStore(saveURL: url)
        let time = HolidayShowtime(hour: 20, minute: 0, label: "8:00 PM")
        store.add(EpcotHolidayShowtimes.showItem(title: "JOYFUL!", location: nil, detail: nil, time: time, on: day))
        XCTAssertFalse(store.containsShowtime(ShowtimeMyDay.item(for: entry("JOYFUL!", times: [at(21)]), at: at(21), park: .epcot)))
        XCTAssertFalse(store.containsShowtime(ShowtimeMyDay.item(for: entry("Other", times: [at(20)]), at: at(20), park: .epcot)))
    }

    func testTheNewKeyPersistsAndSurvivesAReload() {
        let t = at(20)
        let item = ShowtimeMyDay.item(for: entry("Luminous The Symphony of Us", times: [t]), at: t, park: .epcot)
        MyDayStore(saveURL: url).addShowtime(item)
        let reloaded = MyDayStore(saveURL: url)
        XCTAssertEqual(reloaded.items.first?.showtimeKey, item.showtimeKey)
        XCTAssertTrue(reloaded.containsShowtime(item))
    }

    func testASavedListWithoutShowtimeKeyStillLoads() throws {
        let old = """
        [{"id":"6E1D3D52-0F4A-4B58-9C53-2C1F7E0B9A11","title":"Space Mountain","type":"ride",
          "land":"Tomorrowland","parkId":"magic-kingdom","rideId":"Magic Kingdom|Tomorrowland|Space Mountain",
          "isChecked":false,"addedAt":780000000,"scheduledTime":780003600,
          "festivalKey":"festival:show:JOYFUL!|20:0"}]
        """
        try Data(old.utf8).write(to: url)
        let store = MyDayStore(saveURL: url)
        XCTAssertEqual(store.items.count, 1)
        XCTAssertEqual(store.items[0].title, "Space Mountain")
        XCTAssertNil(store.items[0].showtimeKey)
    }
}
