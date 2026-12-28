// EpcotMapUITests.swift — the regression unit tests cannot see: do EPCOT's
// attraction and dining pins on the shared MapKit ParkMapView open the right
// screen when tapped?
//
// Uses launch args and an element(_:) helper, with expectation-based waits
// where timing matters.

import XCTest
import CoreLocation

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

    // MARK: - Festival chip (EPCOT, through Dec 30)

    private func skipIfFestivalOver() throws {
        var orlando = Calendar(identifier: .gregorian)
        orlando.timeZone = TimeZone(identifier: "America/New_York")!
        let firstHiddenDay = orlando.date(from: DateComponents(year: 2026, month: 12, day: 31))!
        try XCTSkipIf(Date() >= firstHiddenDay, "The Festival of the Holidays is over")
    }

    /// The Festival chip is offered on EPCOT; turning it on shows booth pin 17
    /// (Mele Kalikimaka) and opening it gives a booth sheet with no Log Ride.
    /// The map zooms to fit all festival pins, so booth 17 may start inside a
    /// count bubble; tap the bubble that holds it until the number shows.
    private func revealBooth17() -> XCUIElement {
        let pin = element("parkio.map.festival.booth.17")
        var taps = 0
        while !pin.waitForExistence(timeout: 4) && taps < 4 {
            let bubble = app.descendants(matching: .any).matching(NSPredicate(
                format: "identifier BEGINSWITH 'parkio.map.festival.cluster' AND identifier CONTAINS 'mele-kalikimaka-holiday-kitchen'"
            )).firstMatch
            if bubble.exists { bubble.tap() }
            taps += 1
        }
        return pin
    }

    func testFestivalChipShowsBoothPin17AndItsSheetHasNoLogRide() throws {
        try skipIfFestivalOver()

        let chip = element("parkio.map.festivalChip")
        XCTAssertTrue(chip.waitForExistence(timeout: timeout), "The Festival chip is missing on EPCOT")
        XCTAssertFalse(element("parkio.map.festival.booth.17").exists, "festival pins show before the chip is on")

        chip.tap()
        let pin = revealBooth17()
        XCTAssertTrue(pin.exists, "Booth pin 17 did not appear")
        pin.tap()

        let sheet = element("parkio.map.festival.sheet")
        XCTAssertTrue(sheet.waitForExistence(timeout: timeout), "The booth sheet did not open")
        XCTAssertTrue(app.staticTexts["Mele Kalikimaka Holiday Kitchen"].waitForExistence(timeout: timeout))
        XCTAssertTrue(element("parkio.map.festival.addToMyDay").exists, "Add to My Day is missing")
        XCTAssertTrue(element("parkio.map.festival.wished").exists, "the Wished toggle is missing")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Log Ride'")).firstMatch.exists,
                       "a booth sheet must not offer Log Ride")
        XCTAssertFalse(app.staticTexts["Loading…"].exists, "a booth sheet must not show the live-wait pill")
    }

    /// The booth sheet opens at medium height and dismisses by swiping down.
    /// (Tapping empty map dismisses it too; that is checked by hand because a
    /// UI test can't know which map point is free of pins.)
    func testBoothSheetOpensAtMediumAndDismissesBySwipingDown() throws {
        try skipIfFestivalOver()
        let chip = element("parkio.map.festivalChip")
        XCTAssertTrue(chip.waitForExistence(timeout: timeout))
        chip.tap()
        let sheet = element("parkio.map.festival.sheet")

        revealBooth17().tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: timeout))
        // Medium: the sheet leaves the top part of the screen (the map) free.
        XCTAssertGreaterThan(sheet.frame.minY, app.frame.height * 0.3, "the sheet should open at medium height")
        let start = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: sheet)
        wait(for: [gone], timeout: timeout)
    }

    /// The bubble holding booth 17 splits by tapping it alone (no pinch or pan),
    /// within a few taps; on iOS 26 it used to stop splitting after the first zoom.
    func testTappingTheBubbleHoldingBooth17SplitsItWithinFourTaps() throws {
        try skipIfFestivalOver()
        let chip = element("parkio.map.festivalChip")
        XCTAssertTrue(chip.waitForExistence(timeout: timeout))
        chip.tap()
        let pin = element("parkio.map.festival.booth.17")
        var taps = 0
        while !pin.exists, taps < 4 {
            let bubble = app.descendants(matching: .any).matching(NSPredicate(
                format: "identifier BEGINSWITH 'parkio.map.festival.cluster' AND identifier CONTAINS 'mele-kalikimaka-holiday-kitchen'"
            )).firstMatch
            XCTAssertTrue(bubble.waitForExistence(timeout: 10), "no bubble holds booth 17 and the pin is not showing")
            bubble.tap()
            taps += 1
            _ = pin.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(pin.exists, "booth 17 is still inside a bubble after \(taps) taps")
    }

    func testTurningTheFestivalChipOffRemovesTheFestivalPins() throws {
        try skipIfFestivalOver()
        let chip = element("parkio.map.festivalChip")
        XCTAssertTrue(chip.waitForExistence(timeout: timeout))
        chip.tap()
        XCTAssertTrue(revealBooth17().exists)
        chip.tap()
        let gone = expectation(for: NSPredicate(format: "exists == false"),
                               evaluatedWith: element("parkio.map.festival.booth.17"))
        wait(for: [gone], timeout: timeout)
    }
}

/// A restaurant opened through "Show on Map" gets a sheet without Log Ride and
/// without the live-wait "Loading…" pill (dining has no live wait data).
final class EpcotDiningSheetUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 30

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-parkio-uitests", "-parkio-show-epcot-dining-on-map", "-parkio-suppress-location"]
        app.launch()
    }

    override func tearDown() {
        app = nil
        super.tearDown()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    func testDiningSheetHasNoLogRideAndNoLoadingPill() {
        XCTAssertTrue(app.staticTexts["L'Artisan des Glaces"].waitForExistence(timeout: timeout),
                      "the dining sheet did not open for L'Artisan des Glaces")
        XCTAssertTrue(element("parkio.map.sheet.venueType").waitForExistence(timeout: timeout),
                      "a venue-type chip should replace the live-wait pill")

        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Log Ride'")).firstMatch.exists,
                       "a dining sheet must not offer Log Ride")
        // Give a stuck loading pill time to show itself: it must never appear.
        let loading = app.staticTexts["Loading…"]
        XCTAssertFalse(loading.waitForExistence(timeout: 3), "a dining sheet must not show Loading…")
    }
}

/// With a resolved location in World Showcase the nearby-venue cards show;
/// turning Festival on hides them so they can't cover the south pins.
final class EpcotFestivalNearbyCardsUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 30

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        // A resolved fix beside Morocco, set before launch.
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 28.36835, longitude: -81.55105))
        app = XCUIApplication()
        app.launchArguments += ["-parkio-uitests", "-parkio-open-epcot-map"]
        // Start from "not asked yet" whatever the simulator was left with, then
        // allow location the way a guest does. The app only asks from this button.
        app.resetAuthorizationStatus(for: .location)
        app.launch()
        allowLocationFromTheMapButton()
    }

    override func tearDown() {
        app = nil
        super.tearDown()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func allowLocationFromTheMapButton() {
        let button = element("parkio.map.location")
        XCTAssertTrue(button.waitForExistence(timeout: timeout), "the location button is missing")
        // The prompt belongs to the system, not the app, so it is answered there.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow While Using App"]
        // The first tap can land while the map is still settling.
        for _ in 0..<3 where !allow.exists {
            button.tap()
            _ = allow.waitForExistence(timeout: 8)
        }
        XCTAssertTrue(allow.exists, "the location prompt did not appear")
        allow.tap()
    }

    func testNearbyCardsShowWithFestivalOffAndHideWithItOn() throws {
        var orlando = Calendar(identifier: .gregorian)
        orlando.timeZone = TimeZone(identifier: "America/New_York")!
        let firstHiddenDay = orlando.date(from: DateComponents(year: 2026, month: 12, day: 31))!
        try XCTSkipIf(Date() >= firstHiddenDay, "The Festival of the Holidays is over")

        let tray = element("parkio.map.nearbyTray")
        XCTAssertTrue(tray.waitForExistence(timeout: timeout),
                      "the nearby cards should show with Festival off and a resolved location")

        let chip = element("parkio.map.festivalChip")
        if !chip.isHittable { app.scrollViews.containing(.button, identifier: "parkio.map.festivalChip").firstMatch.swipeLeft() }
        XCTAssertTrue(chip.waitForExistence(timeout: timeout))
        chip.tap()

        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: tray)
        wait(for: [gone], timeout: timeout)

        chip.tap()
        XCTAssertTrue(element("parkio.map.nearbyTray").waitForExistence(timeout: timeout),
                      "the nearby cards should come back when Festival is turned off")
    }
}
