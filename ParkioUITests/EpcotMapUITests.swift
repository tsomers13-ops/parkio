// EpcotMapUITests.swift — the regression unit tests cannot see: do EPCOT's
// attraction and dining pins on the shared MapKit ParkMapView open the right
// screen when tapped?
//
// Uses launch args and an element(_:) helper, with expectation-based waits
// where timing matters.

import XCTest

final class EpcotMapUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 30

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        // Deterministic entry: Map tab, EPCOT selected.
        app.launchArguments += ["-parkio-uitests", "-parkio-open-epcot-map"]
        app.launch()
    }

    override func tearDown() {
        app = nil
        super.tearDown()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func anyRouteState() -> XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier IN %@", [
                "walking-route-unavailable",
                "walking-route-available",
                "walking-route-loading",
            ])
        ).firstMatch
    }

    /// Attraction pins carry live wait-time state in their accessibility label
    /// once WaitTimeViewModel's fetch completes — matching on the prefix keeps
    /// this test independent of whether that fetch has resolved yet.
    private func buttonNamed(startingWith prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    // MARK: - Pin navigation

    /// Soarin' — a priority-1 attraction, always visible at the default zoom.
    func testTappingAnEpcotAttractionPinOpensTheRideBottomSheetNotDiningDetail() {
        let pin = buttonNamed(startingWith: "Soarin")
        XCTAssertTrue(pin.waitForExistence(timeout: timeout), "EPCOT attraction pin never appeared on the map")

        pin.tap()

        XCTAssertTrue(
            app.staticTexts["Soarin' Around the World"].waitForExistence(timeout: timeout),
            "ride bottom sheet did not open for the tapped attraction pin"
        )
        XCTAssertFalse(
            element("parkio.dining.detail").exists,
            "an attraction pin opened the dining detail sheet instead of the ride bottom sheet"
        )
    }

    /// The sheet must show an explicit walking-route state, not a straight-line
    /// distance with no route. CI's simulator fix may produce a real route, a
    /// calculation, or an unavailable explanation.
    func testSelectingARideShowsAnExplicitWalkingRouteState() {
        let pin = buttonNamed(startingWith: "Soarin")
        XCTAssertTrue(pin.waitForExistence(timeout: timeout), "EPCOT attraction pin never appeared")
        pin.tap()

        XCTAssertTrue(
            anyRouteState().waitForExistence(timeout: timeout),
            "the ride sheet did not expose an explicit walking-route state"
        )
    }

    /// Dining pins must open the canonical dining detail. This is the
    /// regression path that previously showed ride history and Log Ride.
    func testTappingAnEpcotDiningPinOpensDiningDetailNotRideHistory() {
        // At the default zoom, nearby pins merge into numbered clusters, so a
        // dining pin only appears once the map is zoomed in around it.
        // Connections Eatery is in World Celebration, in the upper middle of
        // the park: double-tap there (each double-tap zooms 2x) until it shows.
        let map = app.maps.firstMatch
        XCTAssertTrue(map.waitForExistence(timeout: timeout), "MapKit surface never appeared")

        let pin = buttonNamed(startingWith: "Connections Eatery")
        var zooms = 0
        while !pin.waitForExistence(timeout: 4) && zooms < 5 {
            map.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32)).doubleTap()
            zooms += 1
        }
        XCTAssertTrue(pin.exists, "Connections Eatery never appeared on the map")
        pin.tap()

        let detail = element("parkio.dining.detail")
        XCTAssertTrue(detail.waitForExistence(timeout: timeout), "dining pin did not open dining detail")
        XCTAssertTrue(app.staticTexts["Connections Eatery"].waitForExistence(timeout: timeout))
        let picker = element("parkio.dining.consumption-picker")
        var swipes = 0
        while !picker.exists && swipes < 8 {
            detail.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(
            picker.waitForExistence(timeout: timeout),
            "dining visit consumption picker is missing from the canonical detail"
        )
        XCTAssertFalse(app.staticTexts["RIDE HISTORY"].exists)
        XCTAssertFalse(app.buttons["Log Ride"].exists)
    }

    // MARK: - Satellite toggle

    /// The map starts on the standard style; the toolbar button switches to
    /// satellite and back.
    func testSatelliteToggleSwitchesMapStyleAndBack() {
        let toSatellite = app.buttons["Show satellite map"]
        XCTAssertTrue(toSatellite.waitForExistence(timeout: timeout), "satellite toggle never appeared")

        toSatellite.tap()
        let toStandard = app.buttons["Show standard map"]
        XCTAssertTrue(toStandard.waitForExistence(timeout: timeout), "toggle did not switch to satellite")

        toStandard.tap()
        XCTAssertTrue(app.buttons["Show satellite map"].waitForExistence(timeout: timeout))
    }

    // MARK: - Filter bar (shared MapOverlayFilterBar)

    /// Smoke test: the filter bar is present and survives a tap without
    /// dismissing the map or crashing.
    func testFilterBarIsPresentAndTappableOnTheMap() {
        let chip = app.buttons["Hide Closed"]
        XCTAssertTrue(chip.waitForExistence(timeout: timeout), "filter bar did not appear on the map")

        chip.tap()

        XCTAssertTrue(app.buttons["Hide Closed"].exists, "toggling a filter chip should not dismiss the map")
    }
}
