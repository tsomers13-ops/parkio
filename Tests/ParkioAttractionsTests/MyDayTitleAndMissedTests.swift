// MyDayTitleAndMissedTests.swift — short show titles, and past shows in My Day.

import XCTest
@testable import Parkio

@MainActor
final class MyDayTitleAndMissedTests: XCTestCase {

    private var url: URL!

    override func setUp() {
        super.setUp()
        url = FileManager.default.temporaryDirectory.appending(path: "MyDay-\(UUID().uuidString).json")
    }
    override func tearDown() {
        try? FileManager.default.removeItem(at: url)
        super.tearDown()
    }

    // MARK: Title cleanup

    func testATrailingAtAndALandOfThePark() {
        XCTAssertEqual(
            ShowtimeMyDay.cleanTitle("Main Street Philharmonic at Main Street, U.S.A.", park: .magicKingdom),
            "Main Street Philharmonic")
        XCTAssertEqual(ShowtimeMyDay.cleanTitle("Show at WORLD SHOWCASE", park: .epcot), "Show")
    }

    func testAnAtWithoutAMatchingLandIsLeftAlone() {
        XCTAssertEqual(ShowtimeMyDay.cleanTitle("Mickey at Town Square Theater", park: .magicKingdom),
                       "Mickey at Town Square Theater")
        // A land of a different park is not this park's land.
        XCTAssertEqual(ShowtimeMyDay.cleanTitle("Main Street Philharmonic at Main Street, U.S.A.", park: .epcot),
                       "Main Street Philharmonic at Main Street, U.S.A.")
        XCTAssertEqual(ShowtimeMyDay.cleanTitle("Candlelight Processional", park: .epcot), "Candlelight Processional")
    }

    func testOnlyTheLastAtIsConsidered() {
        XCTAssertEqual(ShowtimeMyDay.cleanTitle("Meet Up at Home at Main Street, U.S.A.", park: .magicKingdom),
                       "Meet Up at Home")
        XCTAssertEqual(ShowtimeMyDay.cleanTitle("Meet at Main Street, U.S.A. Gate", park: .magicKingdom),
                       "Meet at Main Street, U.S.A. Gate")
    }

    func testNothingLeftOfTheAtKeepsTheName() {
        XCTAssertEqual(ShowtimeMyDay.cleanTitle(" at Main Street, U.S.A.", park: .magicKingdom),
                       " at Main Street, U.S.A.")
    }

    func testTheShowtimesListAndTheNewItemUseTheShortName() throws {
        let t = Date().addingTimeInterval(3600)
        let iso = ISO8601DateFormatter()
        iso.timeZone = LiveShowtimes.timeZone(for: .magicKingdom)
        let event = LiveEvent(id: "e1", name: "Main Street Philharmonic at Main Street, U.S.A.", type: "show",
                              showtimes: [iso.string(from: t)])
        let entries = LiveShowtimes.entries(from: [event], park: .magicKingdom, now: t.addingTimeInterval(-60))
        let entry = try XCTUnwrap(entries.first)
        XCTAssertEqual(entry.name, "Main Street Philharmonic")
        let item = ShowtimeMyDay.item(for: entry, at: t, park: .magicKingdom)
        XCTAssertEqual(item.title, "Main Street Philharmonic")
    }

    func testAnOldSavedItemReadsShortWithoutChangingWhatWasSaved() throws {
        let old = """
        [{"id":"6E1D3D52-0F4A-4B58-9C53-2C1F7E0B9A11","title":"Main Street Philharmonic at Main Street, U.S.A.",
          "type":"show","parkId":"magic-kingdom","isChecked":false,"addedAt":780000000,"scheduledTime":780003600,
          "showtimeKey":"showtime:Magic Kingdom:e1:2026-12-02T14:35:00-05:00"}]
        """
        try Data(old.utf8).write(to: url)
        let item = try XCTUnwrap(MyDayStore(saveURL: url).items.first)
        XCTAssertEqual(item.displayTitle, "Main Street Philharmonic")
        XCTAssertEqual(item.title, "Main Street Philharmonic at Main Street, U.S.A.")
    }

    func testOtherItemTypesKeepTheirTitle() {
        var ride = MyDayItem(title: "Splash at Main Street, U.S.A.", type: .ride, parkId: "magic-kingdom")
        ride.rideId = nil
        XCTAssertEqual(ride.displayTitle, ride.title)
        let note = MyDayItem(title: "Lunch at Main Street, U.S.A.", type: .note, parkId: "magic-kingdom")
        XCTAssertEqual(note.displayTitle, note.title)
    }

    func testTheDuplicateCheckWorksAcrossOldAndNewTitles() {
        let store = MyDayStore(saveURL: url)
        let time = Date(timeIntervalSince1970: 1_796_000_000)
        var old = MyDayItem(title: "Main Street Philharmonic at Main Street, U.S.A.", type: .show, parkId: "magic-kingdom")
        old.scheduledTime = time
        old.showtimeKey = "showtime:Magic Kingdom:e1:old"
        store.add(old)

        var fresh = MyDayItem(title: "Main Street Philharmonic", type: .show, parkId: "magic-kingdom")
        fresh.scheduledTime = time
        fresh.showtimeKey = "showtime:Magic Kingdom:e1:new"
        XCTAssertTrue(store.containsShowtime(fresh))
        XCTAssertFalse(store.addShowtime(fresh))
        store.removeShowtime(fresh)
        XCTAssertTrue(store.items.isEmpty, "removing takes off the old long-titled item too")
    }

    // MARK: Missed shows

    private let now = Date(timeIntervalSince1970: 1_796_000_000)
    private func item(_ type: MyDayItemType, minutesAgo: Double?, checked: Bool = false) -> MyDayItem {
        var i = MyDayItem(title: "Item \(type.rawValue) \(minutesAgo ?? -1)", type: type, parkId: "magic-kingdom")
        i.scheduledTime = minutesAgo.map { now.addingTimeInterval(-$0 * 60) }
        i.isChecked = checked
        return i
    }

    func testAShowMoreThanThirtyMinutesPastIsMissed() {
        XCTAssertTrue(item(.show, minutesAgo: 31).isMissed(now: now))
        XCTAssertTrue(item(.character, minutesAgo: 120).isMissed(now: now))
    }

    func testAShowWithinThirtyMinutesIsNotMissedYet() {
        XCTAssertFalse(item(.show, minutesAgo: 30).isMissed(now: now))
        XCTAssertFalse(item(.show, minutesAgo: 5).isMissed(now: now))
        XCTAssertFalse(item(.show, minutesAgo: -45).isMissed(now: now), "a future show")
    }

    func testRidesDoneShowsAndItemsWithNoTimeAreNeverMissed() {
        XCTAssertFalse(item(.ride, minutesAgo: 300).isMissed(now: now))
        XCTAssertFalse(item(.food, minutesAgo: 300).isMissed(now: now))
        XCTAssertFalse(item(.show, minutesAgo: 300, checked: true).isMissed(now: now))
        XCTAssertFalse(item(.show, minutesAgo: nil).isMissed(now: now))
    }

    func testAMissedShowNoLongerCountsAsRemainingButIsKept() {
        let store = MyDayStore(saveURL: url)
        store.add(item(.show, minutesAgo: 257))     // 2:35 PM at 6:52 PM
        store.add(item(.show, minutesAgo: -60))
        store.add(item(.ride, minutesAgo: 300))
        store.add(item(.note, minutesAgo: nil))
        XCTAssertEqual(store.items.count, 4)
        XCTAssertEqual(store.remainingCount(now: now), 3)
        XCTAssertEqual(store.missedCount(now: now), 1)
        XCTAssertEqual(store.completedCount, 0)
    }

    func testTappingTheCircleOnAMissedShowMarksItDone() {
        let store = MyDayStore(saveURL: url)
        let missed = item(.show, minutesAgo: 120)
        store.add(missed)
        store.toggle(missed)
        XCTAssertEqual(store.completedCount, 1)
        XCTAssertEqual(store.missedCount(now: now), 0)
        XCTAssertEqual(store.remainingCount(now: now), 0)
        XCTAssertEqual(store.items.count, 1, "not deleted")
    }
}
