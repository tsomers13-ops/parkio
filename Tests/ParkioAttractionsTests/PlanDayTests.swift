// PlanDayTests.swift — planning a date ahead in My Day, and what the pickers offer.
// The running example is the trip that asked for it: Disneyland on January 6, 2027.

import XCTest
@testable import Parkio

@MainActor
final class PlanDayTests: XCTestCase {

    private var url: URL!
    private var daysURL: URL {
        url.deletingLastPathComponent().appending(path: url.deletingPathExtension().lastPathComponent + "-days.json")
    }

    private let losAngeles = TimeZone(identifier: "America/Los_Angeles")!
    private let spaceMountain = "Disneyland|Tomorrowland|Space Mountain"
    private let carnationCafe = "Disneyland|Main Street, U.S.A.|Carnation Café"

    /// Always ahead of the clock, whatever year the suite runs in.
    private let tripKey: String = {
        let year = Calendar(identifier: .gregorian).component(.year, from: Date())
        return "\(year + 1)-01-06"
    }()

    override func setUp() {
        super.setUp()
        url = FileManager.default.temporaryDirectory.appending(path: "Plan-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: daysURL)
        super.tearDown()
    }

    private func target(_ id: String) throws -> PlanTarget {
        let a = try XCTUnwrap(RideMasterData.all.first { $0.stableID == id }, "\(id) is not in the data")
        return PlanTarget(stableID: a.stableID, name: a.name, land: a.land, parkId: a.park.backendId)
    }

    private func phoneClock(_ hour: Int, _ minute: Int) throws -> Date {
        try XCTUnwrap(Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()))
    }

    // MARK: Pickers

    func testRideListsHoldOnlyRidesAndFoodListsOnlyRestaurantsInEveryPark() {
        for park in Park.allCases {
            let rides = PlanCatalog.choices(.rides, park: park)
            XCTAssertFalse(rides.isEmpty, "\(park)")
            for ride in rides {
                let type = RideMasterData.typeByStableID[ride.id]
                XCTAssertTrue(type == .ride || type == .transport, "\(ride.name) in \(park) rides is \(String(describing: type))")
            }
            let food = PlanCatalog.choices(.dining, park: park)
            XCTAssertFalse(food.isEmpty, "\(park)")
            for venue in food {
                XCTAssertEqual(RideMasterData.typeByStableID[venue.id]?.isDining, true, "\(venue.name) in \(park) food")
            }
        }
    }

    /// The check above trusts each place's own type. This one goes by other facts: a place
    /// with a menu, or one guests rate as a restaurant, is never offered as a ride.
    func testNoPlaceThatServesFoodIsOfferedAsARideInAnyPark() {
        let restaurants = Set(RideMasterData.all
            .filter { $0.dining != nil || DiningVenueKeys.venueKey(forStableID: $0.stableID) != nil }
            .map(\.stableID))
        for park in Park.allCases {
            XCTAssertTrue(restaurants.contains { $0.hasPrefix(park.rawValue + "|") }, "no restaurants known in \(park)")
            let wrong = PlanCatalog.choices(.rides, park: park).filter { restaurants.contains($0.id) }
            XCTAssertEqual(wrong.map(\.name), [], "\(park)")
        }
    }

    func testDisneylandRidesAndRestaurantsAreInTheirOwnLists() {
        let rides = PlanCatalog.choices(.rides, park: .disneyland).map(\.id)
        let food  = PlanCatalog.choices(.dining, park: .disneyland).map(\.id)
        XCTAssertTrue(rides.contains(spaceMountain))
        XCTAssertFalse(rides.contains(carnationCafe))
        XCTAssertTrue(food.contains(carnationCafe))
        XCTAssertFalse(food.contains(spaceMountain))
    }

    func testARestaurantIsFoundByNameOrByFood() {
        let food = PlanCatalog.choices(.dining, park: .disneyland)
        XCTAssertEqual(PlanCatalog.filter(food, query: "carnation").map(\.name), ["Carnation Café"])
        XCTAssertTrue(PlanCatalog.filter(food, query: "dole whip").map(\.name).contains("The Tropical Hideaway"))
        XCTAssertEqual(PlanCatalog.filter(food, query: "  ").count, food.count)
    }

    func testShipToShoreMarketplaceIsOnTheFrontierlandFoodList() throws {
        let food = PlanCatalog.choices(.dining, park: .disneyland)
        let stand = try XCTUnwrap(PlanCatalog.filter(food, query: "ship to shore").first)
        XCTAssertEqual(stand.name, "Ship to Shore Marketplace")
        XCTAssertEqual(stand.land, "Frontierland")
    }

    func testShowsIncludeTodaysLiveNamesWithTimesMarkedAsToday() throws {
        let now = try XCTUnwrap(PlanDates.date("2026-12-28", hour: 10, in: losAngeles))
        let events = [
            LiveEvent(id: "1", name: "Fantasmic!", type: "show",
                      showtimes: ["2026-12-28T21:00:00-08:00", "2026-12-28T22:30:00-08:00"]),
            LiveEvent(id: "2", name: "Enchanted Tiki Room", type: "show", showtimes: []),
            LiveEvent(id: "3", name: "Meet Mickey", type: "meet", showtimes: []),
            LiveEvent(id: "4", name: "FANTASMIC", type: "show", showtimes: []),
        ]
        let shows = PlanCatalog.choices(.shows, park: .disneyland, events: events, now: now)
        let fantasmic = try XCTUnwrap(shows.first { $0.name == "Fantasmic!" })
        XCTAssertNil(fantasmic.stableID)
        XCTAssertEqual(fantasmic.detail, "Today: 9:00 PM · 10:30 PM")
        XCTAssertEqual(shows.filter { $0.name.caseInsensitiveCompare("fantasmic") == .orderedSame }.count, 0,
                       "the same show twice")
        XCTAssertEqual(shows.filter { $0.name == "Enchanted Tiki Room" }.count, 1, "listed once, from the data")
        XCTAssertFalse(shows.contains { $0.name == "Meet Mickey" })
        XCTAssertEqual(PlanCatalog.sections(shows).last?.title, PlanCatalog.liveSection)

        // A show on a plan never carries today's time.
        XCTAssertNil(PlanCatalog.item(fantasmic, .shows, park: .disneyland).scheduledTime)
    }

    func testFoodIsARestaurantAFoodOrBoth() throws {
        let hideaway = try XCTUnwrap(PlanCatalog.choices(.dining, park: .disneyland)
            .first { $0.name == "The Tropical Hideaway" })

        let place = try XCTUnwrap(PlanCatalog.item(" ", at: hideaway, .dining, location: "", park: .disneyland))
        XCTAssertEqual(place.title, "The Tropical Hideaway")
        XCTAssertEqual(place.type, .food)
        XCTAssertEqual(place.rideId, hideaway.stableID)
        XCTAssertEqual(place.land, "Adventureland")

        let both = try XCTUnwrap(PlanCatalog.item("Dole Whip", at: hideaway, .dining, location: "", park: .disneyland))
        XCTAssertEqual(both.title, "Dole Whip at The Tropical Hideaway")

        let dish = try XCTUnwrap(PlanCatalog.item("Churro", at: nil, .dining, location: "Frontierland", park: .disneyland))
        XCTAssertEqual(dish.title, "Churro")
        XCTAssertEqual(dish.land, "Frontierland")
        XCTAssertNil(dish.rideId)

        XCTAssertNil(PlanCatalog.item("", at: nil, .dining, location: "Frontierland", park: .disneyland))
    }

    // MARK: Adding

    func testAddingToADayKeepsTodayEmptyAndIsNotDoubled() throws {
        let store = MyDayStore(saveURL: url)
        let ride = try target(spaceMountain)

        XCTAssertTrue(store.add(ride, on: tripKey))
        XCTAssertFalse(store.add(ride, on: tripKey))
        XCTAssertEqual(store.items(on: tripKey).map(\.title), ["Space Mountain"])
        XCTAssertTrue(store.items.isEmpty, "a trip must not show in today's plan")
        XCTAssertEqual(store.remainingCount, 0)
        XCTAssertFalse(store.containsRide(spaceMountain))
        XCTAssertTrue(store.isPlanned(ride))
        XCTAssertEqual(store.days, [PlanDay(key: tripKey, parkId: "disneyland")])

        // The same ride can also go on today, and comes off each day by itself.
        XCTAssertTrue(store.add(ride))
        store.remove(ride, on: tripKey)
        XCTAssertTrue(store.items(on: tripKey).isEmpty)
        XCTAssertEqual(store.items.count, 1)
        XCTAssertNotNil(store.day(tripKey), "an empty day stays until it is deleted")
    }

    func testARestaurantAddedFromTheListIsFoodNotARide() throws {
        let store = MyDayStore(saveURL: url)
        store.add(try target(carnationCafe))
        store.add(try target(spaceMountain))
        XCTAssertEqual(store.items.map(\.type), [.food, .ride])
    }

    func testTodaysDateIsTheTodayList() throws {
        let store = MyDayStore(saveURL: url)
        store.addDay(PlanDay(key: MyDayStore.todayKey, parkId: "disneyland"))
        XCTAssertTrue(store.days.isEmpty)
        store.add(try target(spaceMountain), on: MyDayStore.todayKey)
        XCTAssertNil(store.items.first?.planDay)
    }

    // MARK: Times

    func testATimePlannedAtHomeIsTheSameClockTimeAtThePark() throws {
        let store = MyDayStore(saveURL: url)
        var item = MyDayItem(title: "Space Mountain", type: .ride, parkId: "disneyland")
        item.scheduledTime = try phoneClock(9, 30)
        store.add(item, on: tripKey)

        let planned = try XCTUnwrap(store.items(on: tripKey).first)
        XCTAssertEqual(planned.scheduledTime, PlanDates.date(tripKey, hour: 9, minute: 30, in: losAngeles))
        XCTAssertEqual(planned.section, .morning)
        XCTAssertEqual(planned.formattedTime?.hasPrefix("9:30"), true, planned.formattedTime ?? "nil")
        XCTAssertFalse(planned.isMissed())

        // Changing it on the phone's wheel works the same way.
        store.setScheduledTime(try phoneClock(18, 0), alarmMinutesBefore: nil, for: planned)
        let evening = try XCTUnwrap(store.items(on: tripKey).first)
        XCTAssertEqual(evening.scheduledTime, PlanDates.date(tripKey, hour: 18, in: losAngeles))
        XCTAssertEqual(evening.section, .evening)

        store.setScheduledTime(nil, alarmMinutesBefore: nil, for: evening)
        XCTAssertEqual(store.items(on: tripKey).first?.section, .anytime)
    }

    func testDatesAreCalendarDates() throws {
        let tenPMInLA = try XCTUnwrap(PlanDates.date("2027-01-06", hour: 22, in: losAngeles))
        XCTAssertEqual(PlanDates.key(for: tenPMInLA, in: losAngeles), "2027-01-06")
        XCTAssertEqual(PlanDates.key(for: tenPMInLA, in: TimeZone(identifier: "America/New_York")!), "2027-01-07")
        XCTAssertNil(PlanDates.date("soon", hour: 9))
        XCTAssertTrue(PlanDay(key: "2027-01-06", parkId: "disneyland").shortLabel.contains("6"))
    }

    // MARK: Changing days

    func testMovingTheTripKeepsItemsAndClockTimes() throws {
        let store = MyDayStore(saveURL: url)
        let newKey = tripKey.replacingOccurrences(of: "-01-06", with: "-01-08")
        var item = MyDayItem(title: "Lunch", type: .food, parkId: "disneyland")
        item.scheduledTime = try phoneClock(12, 15)
        store.add(item, on: tripKey)
        store.add(try target(spaceMountain), on: tripKey)
        store.add(try target(spaceMountain), on: newKey)

        store.moveDay(tripKey, to: newKey)

        XCTAssertEqual(store.days.map(\.key), [newKey])
        XCTAssertTrue(store.items(on: tripKey).isEmpty)
        XCTAssertEqual(store.items(on: newKey).map(\.title).sorted(), ["Lunch", "Space Mountain"])
        XCTAssertEqual(store.items(on: newKey).first { $0.title == "Lunch" }?.scheduledTime,
                       PlanDates.date(newKey, hour: 12, minute: 15, in: losAngeles))
    }

    func testWhenTheDayComesItsItemsAreToday() throws {
        let store = MyDayStore(saveURL: url)
        store.add(try target(spaceMountain), on: tripKey)
        store.moveDay(tripKey, to: MyDayStore.todayKey)      // stands in for the calendar catching up
        XCTAssertEqual(store.items.map(\.title), ["Space Mountain"])
        XCTAssertTrue(store.upcomingDays.isEmpty)
        XCTAssertTrue(store.pastDays.isEmpty)
    }

    func testClearingTodayAndDeletingADayLeaveTheOtherAlone() throws {
        let store = MyDayStore(saveURL: url)
        store.add(try target(spaceMountain))
        store.add(try target(carnationCafe), on: tripKey)
        store.clearAll()
        XCTAssertEqual(store.allItems.map(\.title), ["Carnation Café"])

        store.add(try target(spaceMountain))
        store.removeDay(tripKey)
        XCTAssertEqual(store.allItems.map(\.title), ["Space Mountain"])
        XCTAssertTrue(store.days.isEmpty)
    }

    func testCheckingOffAPastDayBelongsToThatDay() throws {
        let now = try XCTUnwrap(PlanDates.date("2027-01-09", hour: 12, in: losAngeles))
        var item = MyDayItem(title: "Space Mountain", type: .ride, parkId: "disneyland")
        XCTAssertEqual(item.visitDate(now: now), now)
        item.planDay = "2027-01-06"
        item.timeZoneID = losAngeles.identifier
        XCTAssertEqual(PlanDates.key(for: item.visitDate(now: now), in: losAngeles), "2027-01-06")
    }

    // MARK: Saved data

    func testPlansSurviveARelaunch() throws {
        let store = MyDayStore(saveURL: url)
        store.addDay(PlanDay(key: tripKey, parkId: "california-adventure"))
        store.add(try target(spaceMountain), on: tripKey)

        let reopened = MyDayStore(saveURL: url)
        XCTAssertEqual(reopened.days, [PlanDay(key: tripKey, parkId: "california-adventure")])
        XCTAssertEqual(reopened.items(on: tripKey), store.items(on: tripKey))

        // The day comes back from its items if its own file is lost.
        try FileManager.default.removeItem(at: daysURL)
        XCTAssertEqual(MyDayStore(saveURL: url).days, [PlanDay(key: tripKey, parkId: "disneyland")])
    }

    /// My Day's item exactly as 1.0.9 (36) saved it. Don't change it with the app's own type.
    private struct ItemIn1_0_9: Codable {
        var id = UUID()
        var title: String
        var type: String
        var land: String?
        var parkId: String?
        var rideId: String?
        var detail: String?
        var isChecked = false
        var addedAt = Date(timeIntervalSinceReferenceDate: 820_000_000)
        var scheduledTime: Date?
        var festivalKey: String?
        var showtimeKey: String?
    }

    func testTodaysListSurvivesTheUpdateFrom1_0_9() throws {
        let time = try phoneClock(19, 30)
        let old = [
            ItemIn1_0_9(title: "Space Mountain", type: "ride", land: "Tomorrowland", parkId: "disneyland",
                        rideId: spaceMountain, isChecked: true),
            ItemIn1_0_9(title: "Haunted Mansion", type: "ride", parkId: "magic-kingdom",
                        rideId: "Magic Kingdom|Liberty Square|Haunted Mansion"),
            ItemIn1_0_9(title: "Churro", type: "food", land: "Frontierland", detail: "by the bridge"),
            ItemIn1_0_9(title: "Fantasmic!", type: "show", parkId: "disneyland", scheduledTime: time,
                        showtimeKey: "showtime:disneyland:1:2026-12-28T19:30:00-08:00"),
            ItemIn1_0_9(title: "Meet Mickey", type: "character", parkId: "disneyland"),
            ItemIn1_0_9(title: "Ears", type: "shopping"),
            ItemIn1_0_9(title: "Sunscreen", type: "note"),
            ItemIn1_0_9(title: "Meet Sam", type: "custom"),
        ]
        try JSONEncoder().encode(old).write(to: url)

        func check(_ items: [MyDayItem], _ when: String) {
            XCTAssertEqual(items.count, old.count, when)
            for (item, was) in zip(items, old) {
                XCTAssertEqual(item.id, was.id, when)
                XCTAssertEqual(item.title, was.title, when)
                XCTAssertEqual(item.type.rawValue, was.type, "\(was.title) \(when)")
                XCTAssertEqual(item.land, was.land, when)
                XCTAssertEqual(item.parkId, was.parkId, when)
                XCTAssertEqual(item.rideId, was.rideId, when)
                XCTAssertEqual(item.detail, was.detail, when)
                XCTAssertEqual(item.isChecked, was.isChecked, when)
                XCTAssertEqual(item.addedAt, was.addedAt, when)
                XCTAssertEqual(item.scheduledTime, was.scheduledTime, when)
                XCTAssertEqual(item.showtimeKey, was.showtimeKey, when)
                XCTAssertNil(item.planDay, when)
            }
        }

        let updated = MyDayStore(saveURL: url)
        check(updated.items, "on the first launch after the update")
        XCTAssertTrue(updated.days.isEmpty)

        // Planning the trip writes the new format; today's list comes back whole.
        updated.add(try target(spaceMountain), on: tripKey)
        let relaunched = MyDayStore(saveURL: url)
        check(relaunched.items, "after a trip was added")
        XCTAssertEqual(relaunched.items(on: tripKey).map(\.title), ["Space Mountain"])
    }

    func testAListSavedByAnEarlierVersionIsStillTodaysList() throws {
        let old = """
        [{"id":"6E1D3D52-0F4A-4B58-9C53-2C1F7E0B9A11","title":"Space Mountain","type":"ride","land":"Tomorrowland",
          "parkId":"disneyland","rideId":"\(spaceMountain)","isChecked":true,"addedAt":780000000},
         {"id":"6E1D3D52-0F4A-4B58-9C53-2C1F7E0B9A12","title":"Carnation Café","type":"ride",
          "parkId":"disneyland","rideId":"\(carnationCafe)","isChecked":false,"addedAt":780000000}]
        """
        try Data(old.utf8).write(to: url)
        let store = MyDayStore(saveURL: url)
        XCTAssertEqual(store.items.map(\.title), ["Space Mountain", "Carnation Café"])
        XCTAssertEqual(store.items.map(\.isChecked), [true, false])
        XCTAssertTrue(store.days.isEmpty)
        // The restaurant was saved as a ride by the old list; it is food now.
        XCTAssertEqual(store.items.map(\.type), [.ride, .food])
    }
}
