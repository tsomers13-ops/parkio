// DiningQuickCheckTests.swift — one-tap dining check-off.

import XCTest
import SwiftData
@testable import Parkio

@MainActor
final class DiningQuickCheckTests: XCTestCase {

    private var calendar = Calendar(identifier: .gregorian)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeRide() throws -> (Ride, ModelContext) {
        let schema = Schema([Ride.self, RideLog.self])
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let ride = Ride(
            id: "Magic Kingdom|Main Street, U.S.A.|Main Street Bakery",
            name: "Main Street Bakery", park: "Magic Kingdom", land: "Main Street, U.S.A.", order: 0
        )
        context.insert(ride)
        try context.save()
        return (ride, context)
    }

    private func addLog(
        _ ride: Ride, _ context: ModelContext, at date: Date,
        consumption: DiningConsumption? = nil
    ) {
        let log = RideLog(date: date, ride: ride, diningConsumption: consumption)
        context.insert(log)
        ride.logs.append(log)
        try? context.save()
    }

    func testQuickCheckLogsOneDatedVisitWithNoConsumption() throws {
        let (ride, context) = try makeRide()
        XCTAssertFalse(ride.isRidden)

        XCTAssertTrue(DiningQuickCheck.check(ride, in: context, now: now, calendar: calendar))

        XCTAssertEqual(ride.logs.count, 1)
        XCTAssertTrue(ride.isRidden)
        XCTAssertEqual(ride.logs[0].date, now)
        XCTAssertNil(ride.logs[0].diningConsumption)   // shown as "Not specified"
        XCTAssertTrue(DiningQuickCheck.isChecked(ride, now: now, calendar: calendar))
    }

    func testCheckingTwiceDoesNotDoubleCount() throws {
        let (ride, context) = try makeRide()
        DiningQuickCheck.check(ride, in: context, now: now, calendar: calendar)
        XCTAssertFalse(DiningQuickCheck.check(ride, in: context, now: now, calendar: calendar))
        XCTAssertEqual(ride.logs.count, 1)
    }

    func testUncheckRemovesOnlyTodaysQuickCheck() throws {
        let (ride, context) = try makeRide()
        let yesterday = now.addingTimeInterval(-86_400 * 2)
        addLog(ride, context, at: yesterday)                          // older quick-style visit
        addLog(ride, context, at: now, consumption: .foodAndDrink)    // detailed visit today
        DiningQuickCheck.check(ride, in: context, now: now, calendar: calendar)
        XCTAssertEqual(ride.logs.count, 3)

        XCTAssertEqual(DiningQuickCheck.uncheck(ride, in: context, now: now, calendar: calendar), 1)

        XCTAssertEqual(ride.logs.count, 2)
        XCTAssertTrue(ride.logs.contains { $0.date == yesterday })
        XCTAssertTrue(ride.logs.contains { $0.diningConsumption == .foodAndDrink })
        XCTAssertFalse(DiningQuickCheck.isChecked(ride, now: now, calendar: calendar))
        XCTAssertEqual(try context.fetch(FetchDescriptor<RideLog>()).count, 2)
    }

    func testUncheckNeverRemovesDetailedOrOlderVisits() throws {
        let (ride, context) = try makeRide()
        addLog(ride, context, at: now, consumption: .food)
        addLog(ride, context, at: now.addingTimeInterval(-86_400 * 3))

        XCTAssertEqual(DiningQuickCheck.uncheck(ride, in: context, now: now, calendar: calendar), 0)
        XCTAssertEqual(ride.logs.count, 2)
    }

    func testToggleChecksThenUnchecks() throws {
        let (ride, context) = try makeRide()
        XCTAssertTrue(DiningQuickCheck.toggle(ride, in: context, now: now, calendar: calendar))
        XCTAssertEqual(ride.logs.count, 1)
        XCTAssertFalse(DiningQuickCheck.toggle(ride, in: context, now: now, calendar: calendar))
        XCTAssertEqual(ride.logs.count, 0)
        XCTAssertFalse(ride.isRidden)
    }

    func testOnTheSameDayAtTheOtherEndOfTheDayStillCountsAsToday() throws {
        let (ride, context) = try makeRide()
        let morning = calendar.startOfDay(for: now).addingTimeInterval(60)
        let evening = calendar.startOfDay(for: now).addingTimeInterval(86_400 - 60)
        DiningQuickCheck.check(ride, in: context, now: morning, calendar: calendar)
        XCTAssertTrue(DiningQuickCheck.isChecked(ride, now: evening, calendar: calendar))
    }

    // MARK: - Ratings count a visit once

    func testRatingAfterAQuickCheckAddsNoSecondVisit() throws {
        let (ride, context) = try makeRide()
        DiningQuickCheck.check(ride, in: context, now: now, calendar: calendar)
        // Both the private rating sheet and the community "rate" path call this.
        ride.logVisitIfNeeded(in: context)
        ride.logVisitIfNeeded(in: context)
        XCTAssertEqual(ride.logs.count, 1)
    }

    func testQuickCheckAfterRatingAddsNoSecondVisit() throws {
        let (ride, context) = try makeRide()
        ride.logVisitIfNeeded(in: context)               // what rating a venue logs
        XCTAssertEqual(ride.logs.count, 1)
        // The rating's visit has the quick-check shape, so the circle reads as
        // checked and a tap removes it rather than adding a duplicate.
        XCTAssertTrue(DiningQuickCheck.isChecked(ride))
        XCTAssertFalse(DiningQuickCheck.check(ride, in: context))
        XCTAssertEqual(ride.logs.count, 1)
    }
}
