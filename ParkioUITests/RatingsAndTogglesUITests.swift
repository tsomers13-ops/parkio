import XCTest

/// Festival toggles read as "Tasted, off" / "Tasted, on" (never "Selected"), and
/// the confirmation after a shared rating. Ratings are answered by an in-memory
/// stub (`-parkio-stub-ratings`), so nothing here reaches parkio.info.
final class RatingsAndTogglesUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 20

    override func setUpWithError() throws {
        continueAfterFailure = false
        var orlando = Calendar(identifier: .gregorian)
        orlando.timeZone = TimeZone(identifier: "America/New_York")!
        let firstHiddenDay = orlando.date(from: DateComponents(year: 2026, month: 12, day: 31))!
        try XCTSkipIf(Date() >= firstHiddenDay, "The Festival of the Holidays is over")
        app = XCUIApplication()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// EPCOT home → festival → search → first matching item.
    private func openFestivalItem(searching text: String) {
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location",
                                "-parkio-stub-ratings"]
        app.launch()

        let card = element("parkio.festival.holidays.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()

        let search = app.textFields["parkio.festival.holidays.search"]
        XCTAssertTrue(element("parkio.festival.holidays.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        XCTAssertTrue(search.exists && search.isHittable, "Search field missing")
        search.tap()
        search.typeText("\(text)\n")

        let row = element("parkio.festival.holidays.item")
        XCTAssertTrue(row.waitForExistence(timeout: timeout), "The matching item is not listed")
        row.tap()
        XCTAssertTrue(element("parkio.festival.item.screen").waitForExistence(timeout: timeout))
    }

    // MARK: - Toggles read "Tasted, off" / "Tasted, on"

    func testWishedTastedAndFavoriteReadOffAndOnAndNeverSelected() {
        openFestivalItem(searching: "Cheese Fondue")

        for (title, id) in [("Wished", "wished"), ("Tasted", "tasted"), ("Favorite", "favorite")] {
            let toggle = element("parkio.festival.item.\(id)")
            XCTAssertTrue(toggle.waitForExistence(timeout: timeout), title)

            // A switch-style element whose spoken name is the title and whose value is on|off.
            XCTAssertEqual(toggle.elementType, .switch, "\(title) should be a toggle element")
            XCTAssertEqual(toggle.label, title)
            XCTAssertEqual(toggle.value as? String, "off", "\(title) starts off")
            assertNeverSelected(toggle, title)

            toggle.tap()
            XCTAssertEqual(toggle.value as? String, "on", "\(title) after one tap")
            XCTAssertEqual(toggle.label, title)
            assertNeverSelected(toggle, title)

            toggle.tap()   // leave the saved state as it was
            XCTAssertEqual(toggle.value as? String, "off", "\(title) after two taps")
            assertNeverSelected(toggle, title)
        }
    }

    /// No Selected trait on the toggle or on any button inside it. (The decorative icon is
    /// hidden from VoiceOver with accessibilityHidden; XCUITest still lists it, so it is not
    /// asserted here — the traits VoiceOver actually reads are.)
    private func assertNeverSelected(_ toggle: XCUIElement, _ title: String,
                                     file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(toggle.isSelected, "\(title) carries the Selected trait", file: file, line: line)
        let selectedButtons = toggle.descendants(matching: .button)
            .matching(NSPredicate(format: "isSelected == true"))
        XCTAssertEqual(selectedButtons.count, 0,
                       "\(title) contains a button announced as Selected: \(toggle.debugDescription)",
                       file: file, line: line)
    }

    // MARK: - Confirmation after a shared rating

    /// Taps the My Rating stars and picks a value from the list ("0" is No Rating).
    private func choose(_ value: String) {
        let mine = element("parkio.rating.mine")
        XCTAssertTrue(mine.waitForExistence(timeout: timeout), "My Rating stars missing")
        let ready = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: mine)
        wait(for: [ready], timeout: timeout)
        mine.tap()
        let option = element("parkio.rating.option\(value)")
        XCTAssertTrue(option.waitForExistence(timeout: timeout), "menu row \(value) missing")
        // Let the popover finish appearing, then, on a short screen where the
        // list scrolls, bring the row into view.
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: option)
        _ = XCTWaiter.wait(for: [settled], timeout: 3)
        for _ in 0..<4 where !option.isHittable {
            scrollChoices(down: value == "0" || (Double(value) ?? 0) < 2.5)
        }
        option.tap()
    }

    /// Drags inside the choices list. XCUIElement.swipeUp()/swipeDown() refuse the popover's
    /// scroll view on iOS 27 ("visible frame is empty") even though it is on screen, so drag
    /// by coordinate instead. `down` reveals the top of the list; otherwise the bottom.
    private func scrollChoices(down: Bool) {
        let list = element("parkio.rating.choices")
        let from = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: down ? 0.2 : 0.8))
        let to   = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: down ? 0.8 : 0.2))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    private func assertConfirmation(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let note = element("parkio.community.confirmation")
        XCTAssertTrue(note.waitForExistence(timeout: timeout), "no confirmation after the rating", file: file, line: line)
        XCTAssertEqual(note.label, text, file: file, line: line)
    }

    func testFestivalItemRatingConfirmsThenUpdates() {
        openFestivalItem(searching: "Cheese Fondue")

        choose("4.5")
        assertConfirmation("Thanks, your rating is saved.")

        choose("5")
        assertConfirmation("Rating updated.")

        // Festival ratings can be taken back.
        choose("0")
        assertConfirmation("Rating removed.")
    }

    func testRestaurantRatingConfirmsThenUpdates() {
        app.launchArguments += ["-parkio-uitests", "-parkio-open-epcot-dining", "-parkio-suppress-location",
                                "-parkio-stub-ratings"]
        app.launch()
        let venue = app.staticTexts["Akershus Royal Banquet Hall"].firstMatch
        XCTAssertTrue(venue.waitForExistence(timeout: timeout))
        venue.tap()
        XCTAssertTrue(element("parkio.dining.detail").waitForExistence(timeout: timeout))

        choose("4")
        assertConfirmation("Thanks, your rating is saved.")

        choose("3.5")
        assertConfirmation("Rating updated.")

        // A restaurant rating can be changed but not removed.
        element("parkio.rating.mine").tap()
        let noRating = element("parkio.rating.option0")
        XCTAssertTrue(noRating.waitForExistence(timeout: timeout))
        for _ in 0..<4 where !noRating.isHittable { scrollChoices(down: true) }
        XCTAssertFalse(noRating.isEnabled, "No Rating must be greyed out for a rated restaurant")
    }

    // MARK: - Ride detail

    /// EPCOT list → Rides → Spaceship Earth.
    private func openSpaceshipEarth(extra: [String] = []) {
        app.launchArguments += ["-parkio-uitests", "-parkio-open-epcot-dining", "-parkio-suppress-location",
                                "-parkio-stub-ratings"] + extra
        app.launch()
        let rides = app.buttons["Rides"].firstMatch
        XCTAssertTrue(rides.waitForExistence(timeout: timeout), "Rides filter chip missing")
        rides.tap()
        let ride = app.staticTexts["Spaceship Earth"].firstMatch
        XCTAssertTrue(ride.waitForExistence(timeout: timeout), "Spaceship Earth not listed")
        ride.tap()
    }

    func testRideRatingCardRatesInHalfStarsAndNeverLogsTheRide() {
        openSpaceshipEarth()
        let notYet = app.staticTexts["Not yet ridden"]
        XCTAssertTrue(notYet.waitForExistence(timeout: timeout), "detail did not open")

        // Overall only: no link to Taste / Value / Quality.
        choose("4.5")
        assertConfirmation("Thanks, your rating is saved.")
        XCTAssertTrue(app.staticTexts["Not yet ridden"].exists, "rating a ride must not log it")
        let all = element("parkio.rating.all")
        let averaged = expectation(for: NSPredicate(format: "label CONTAINS '4.5'"), evaluatedWith: all)
        wait(for: [averaged], timeout: timeout)
        XCTAssertFalse(element("parkio.rating.details").exists, "rides carry Overall only")

        // Take it back.
        choose("0")
        assertConfirmation("Rating removed.")
        XCTAssertTrue(app.staticTexts["Not yet ridden"].exists)
    }

    func testRideRatingsAreUnavailableWhenTheRouteIsMissing() {
        openSpaceshipEarth(extra: ["-parkio-stub-ratings-down"])
        XCTAssertTrue(element("parkio.ride.rating.unavailable").waitForExistence(timeout: timeout))
        XCTAssertEqual(element("parkio.ride.rating.unavailable").label, "Ratings aren't available right now.")
        XCTAssertFalse(element("parkio.rating.mine").exists, "no rating control when ratings are down")
        XCTAssertFalse(app.staticTexts["No guest ratings yet"].exists, "unavailable must never read as zero")
    }

    func testMyRideRatingsListsTheRatedRide() {
        openSpaceshipEarth()
        choose("4")
        assertConfirmation("Thanks, your rating is saved.")

        app.buttons["Done"].tap()
        app.tabBars.buttons["Profile"].tap()
        let link = element("parkio.profile.myRideRatings")
        XCTAssertTrue(link.waitForExistence(timeout: timeout))
        link.tap()
        let row = element("parkio.myRideRatings.row")
        XCTAssertTrue(row.waitForExistence(timeout: timeout), "rated ride missing from My ride ratings")
        XCTAssertTrue(row.label.contains("Spaceship Earth"))
        XCTAssertTrue(row.label.contains("4 out of 5"))
    }

    // MARK: - Dining check-off

    func testDiningRowCheckCircleLogsAndUnchecksAVisit() {
        app.launchArguments += ["-parkio-uitests", "-parkio-open-epcot-dining", "-parkio-suppress-location"]
        app.launch()
        let check = element("parkio.dining.checkButton.Akershus Royal Banquet Hall")
        XCTAssertTrue(check.waitForExistence(timeout: timeout), "dining row has no check circle")
        XCTAssertEqual(check.label, "Not visited")
        check.tap()
        XCTAssertEqual(check.label, "Visited")
        check.tap()
        XCTAssertEqual(check.label, "Not visited")
    }
}
