// MyDayRideLogTests.swift — one ride, one visit, from My Day or the map.

import SwiftData
import XCTest
@testable import Parkio

@MainActor
final class MyDayRideLogTests: XCTestCase {

    private let rideID = "Disneyland|Tomorrowland|Space Mountain"
    private var url: URL!
    private var store: MyDayStore!
    private var container: ModelContainer!
    private var context: ModelContext!
    private var ride: Ride!

    override func setUp() async throws {
        url = FileManager.default.temporaryDirectory.appending(path: "Log-\(UUID().uuidString).json")
        store = MyDayStore(saveURL: url)
        let schema = Schema([Ride.self, RideLog.self, WaitTimeCache.self, ParkVisit.self])
        container = try ModelContainer(for: schema,
                                       configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true))
        context = ModelContext(container)
        ride = Ride(id: rideID, name: "Space Mountain", park: "Disneyland", land: "Tomorrowland", order: 0)
        context.insert(ride)
        try context.save()
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent()
            .appending(path: url.deletingPathExtension().lastPathComponent + "-days.json"))
    }

    @discardableResult
    private func addItem(type: MyDayItemType = .ride, on day: String? = nil, addedAt: Date = Date()) -> UUID {
        var item = MyDayItem(title: "Space Mountain", type: type, parkId: "disneyland", addedAt: addedAt)
        item.rideId = rideID
        store.add(item, on: day)
        return item.id
    }

    private var item: MyDayItem { store.allItems[0] }
    private func tap() { MyDayRideLog.toggle(item, ride: ride, store: store, context: context) }
    private func visits() throws -> [ParkVisit] { try context.fetch(FetchDescriptor<ParkVisit>()) }

    private func logElsewhere(at date: Date) throws {
        let log = RideLog(date: date, ride: ride)
        context.insert(log)
        ride.logs.append(log)
        try context.save()
    }

    func testTheRowLogsOneVisitAndUndoTakesItBack() throws {
        addItem()
        tap()
        XCTAssertTrue(item.isChecked)
        XCTAssertEqual(ride.logs.count, 1)
        XCTAssertEqual(ride.logs.first?.myDayItemId, item.id.uuidString)
        XCTAssertNotNil(MyDayRideLog.visit(for: item, ride: ride))
        XCTAssertEqual(try visits().map(\.parkId), ["disneyland"])

        tap()
        XCTAssertFalse(item.isChecked)
        XCTAssertTrue(ride.logs.isEmpty)
        XCTAssertTrue(try visits().isEmpty)

        tap()
        XCTAssertEqual(ride.logs.count, 1, "logging again after an undo")
    }

    func testLoggingOnTheMapFinishesTheMyDayItemWithOneVisit() throws {
        addItem()
        XCTAssertFalse(MyDayRideLog.isLoggedToday(ride))
        try MyDayRideLog.logFromMap(ride, store: store, context: context)
        XCTAssertTrue(item.isChecked)
        XCTAssertEqual(ride.logs.count, 1)
        XCTAssertTrue(MyDayRideLog.isLoggedToday(ride))

        // Undone in My Day, the visit goes with it.
        tap()
        XCTAssertFalse(item.isChecked)
        XCTAssertTrue(ride.logs.isEmpty)
    }

    func testARideLoggedElsewhereSinceItWasAddedIsNotLoggedTwice() throws {
        addItem(addedAt: Date().addingTimeInterval(-1))
        try logElsewhere(at: Date())       // the ride's page or Quick Log
        tap()
        XCTAssertTrue(item.isChecked)
        XCTAssertEqual(ride.logs.count, 1)

        // Undo leaves the visit that was not made here.
        tap()
        XCTAssertFalse(item.isChecked)
        XCTAssertEqual(ride.logs.count, 1)
    }

    func testAnEarlierRideDoesNotStandForOneAddedLater() throws {
        try logElsewhere(at: Date().addingTimeInterval(-60))
        addItem()
        tap()
        XCTAssertEqual(ride.logs.count, 2, "going again is another ride")
    }

    func testLogAgainOnTheMapIsAnotherRide() throws {
        addItem()
        tap()
        try MyDayRideLog.logFromMap(ride, store: store, context: context)
        XCTAssertEqual(ride.logs.count, 2)
        XCTAssertTrue(item.isChecked)
        tap()
        XCTAssertEqual(ride.logs.count, 1, "undo takes back only the row's own visit")
    }

    func testTheMapLeavesAPlannedDayAlone() throws {
        let year = Calendar(identifier: .gregorian).component(.year, from: Date())
        addItem(on: "\(year + 1)-01-06")
        try MyDayRideLog.logFromMap(ride, store: store, context: context)
        XCTAssertFalse(item.isChecked, "a ride today is not the one planned for the trip")
        XCTAssertNil(ride.logs.first?.myDayItemId)
    }

    func testFoodAndShowsAreMarkedDoneWithoutARideVisit() {
        addItem(type: .food)
        tap()
        XCTAssertTrue(item.isChecked)
        XCTAssertTrue(ride.logs.isEmpty)
        tap()
        XCTAssertFalse(item.isChecked)
    }

    func testDeletingALoggedItemTakesItsVisit() throws {
        addItem()
        tap()
        MyDayRideLog.delete(item, store: store, context: context)
        XCTAssertTrue(store.allItems.isEmpty)
        XCTAssertTrue(ride.logs.isEmpty)
        XCTAssertTrue(try visits().isEmpty)
    }
}
