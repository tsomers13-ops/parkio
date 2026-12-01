// AttractionAvailabilityTests.swift — section placement for the attractions list.
//
// A ride leaves the main list only when TRUSTED live data says DOWN or
// REFURBISHMENT. No data, failed data and stale data keep everything in place.

import XCTest
@testable import Parkio

final class AttractionAvailabilityTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func state(
        _ status: RideStatus,
        age: TimeInterval = 30,
        flaggedStale: Bool = false
    ) -> LiveRideState {
        LiveRideState(
            id: "ride", name: "Space Mountain", land: "", parkId: "magic-kingdom",
            status: status, waitMinutes: nil, singleRiderWaitMinutes: nil,
            lightningLaneAvailable: false, trend: .stable, trendDeltaMinutes: 0,
            fetchedAt: now.addingTimeInterval(-age), isStale: flaggedStale
        )
    }

    private func group(_ s: LiveRideState?) -> AttractionAvailabilityGroup {
        AttractionAvailability.group(for: s, now: now)
    }

    func testOperatingStaysInTheMainList() {
        XCTAssertEqual(group(state(.operating)), .available)
    }

    func testDownGoesToTemporarilyDown() {
        XCTAssertEqual(group(state(.down)), .temporarilyDown)
    }

    func testRefurbishmentGoesToItsOwnSection() {
        XCTAssertEqual(group(state(.refurbishment)), .refurbishment)
    }

    func testClosedKeepsTodaysBehaviourInTheMainList() {
        XCTAssertEqual(group(state(.closed)), .available)
    }

    func testUnknownStatusStaysInTheMainList() {
        XCTAssertEqual(group(state(.unknown)), .available)
    }

    func testNoLiveDataShowsNoDownSection() {
        XCTAssertEqual(group(nil), .available)
    }

    func testStaleDataNeverHidesARide() {
        XCTAssertEqual(group(state(.down, age: 601)), .available)
        XCTAssertEqual(group(state(.refurbishment, age: 601)), .available)
        XCTAssertEqual(group(state(.down, flaggedStale: true)), .available)
    }

    func testDataExactlyAtTheThresholdIsStillTrusted() {
        XCTAssertEqual(group(state(.down, age: 600)), .temporarilyDown)
    }

    func testRideReturnsOnTheNextRefreshOnceOperating() {
        // Same ride, two consecutive live states: nothing is remembered between them.
        XCTAssertEqual(group(state(.down)), .temporarilyDown)
        XCTAssertEqual(group(state(.operating, age: 5)), .available)
    }

    func testSectionsCollapseOnlyAboveFiveRides() {
        XCTAssertFalse(AttractionAvailability.isCollapsible(count: 1))
        XCTAssertFalse(AttractionAvailability.isCollapsible(count: 5))
        XCTAssertTrue(AttractionAvailability.isCollapsible(count: 6))
    }
}
