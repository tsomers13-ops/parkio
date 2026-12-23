import XCTest

/// The Festival of the Holidays card on the EPCOT home screen and the smaller
/// link on the EPCOT dining list. The festival ends December 30, 2026, so these
/// are skipped once it is over (the card is then hidden by design).
final class HolidayFestivalEntryUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 15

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

    func testEpcotHomeShowsTheFestivalCardAndItOpensTheFestivalScreen() {
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()

        let card = element("parkio.festival.holidays.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout), "Festival card missing on the EPCOT home screen")
        XCTAssertTrue(card.label.contains("Festival of the Holidays"))
        card.tap()

        XCTAssertTrue(element("parkio.festival.holidays.entertainment").waitForExistence(timeout: timeout),
                      "The festival screen did not open")
    }

    func testSearchOpensAnItemAndWishedCanBeToggled() {
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()

        let card = element("parkio.festival.holidays.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()

        // The field sits below the entertainment cards in a lazy list, so it
        // only exists once it has been scrolled near.
        let search = app.textFields["parkio.festival.holidays.search"]
        XCTAssertTrue(element("parkio.festival.holidays.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        XCTAssertTrue(search.exists && search.isHittable, "Search field missing")
        search.tap()
        search.typeText("Cheese Fondue")

        let showing = element("parkio.festival.holidays.showing")
        XCTAssertTrue(showing.waitForExistence(timeout: timeout))
        let narrowed = NSPredicate(format: "label BEGINSWITH 'Showing 1 of'")
        wait(for: [expectation(for: narrowed, evaluatedWith: showing)], timeout: timeout)

        search.typeText("\n")
        let row = element("parkio.festival.holidays.item")
        XCTAssertTrue(row.waitForExistence(timeout: timeout), "The matching item is not listed")
        row.tap()

        XCTAssertTrue(element("parkio.festival.item.screen").waitForExistence(timeout: timeout))
        let wished = element("parkio.festival.item.wished")   // a toggle, not a plain button
        XCTAssertTrue(wished.waitForExistence(timeout: timeout))
        let before = wished.value as? String
        wished.tap()
        XCTAssertNotEqual(wished.value as? String, before, "Wished did not toggle")
        wished.tap()   // leave the saved state as it was
        XCTAssertEqual(wished.value as? String, before)
    }

    func testDiningListKeepsASmallerLinkToTheFestival() {
        app.launchArguments += ["-parkio-uitests", "-parkio-open-epcot-dining", "-parkio-suppress-location"]
        app.launch()

        let link = element("parkio.festival.holidays.entry")
        XCTAssertTrue(link.waitForExistence(timeout: timeout), "Festival link missing on the dining list")
        link.tap()
        XCTAssertTrue(element("parkio.festival.holidays.entertainment").waitForExistence(timeout: timeout))
    }

    /// Regression: adding a Candlelight showtime to My Day and then scrolling the
    /// filtered food list used to freeze the app for 30+ seconds.
    func testAddingAShowtimeThenScrollingTheFilteredListStaysResponsive() {
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()
        let card = element("parkio.festival.holidays.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()

        let search = app.textFields["parkio.festival.holidays.search"]
        XCTAssertTrue(element("parkio.festival.holidays.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        XCTAssertTrue(search.exists && search.isHittable, "Search field missing")

        // Taste one item first, so the Tasted filter has something to show.
        search.tap()
        search.typeText("Coffee-Mocha\n")
        let row = element("parkio.festival.holidays.item")
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        row.tap()
        let tasted = element("parkio.festival.item.tasted")
        XCTAssertTrue(tasted.waitForExistence(timeout: timeout))
        tasted.tap()
        app.navigationBars.buttons.firstMatch.tap()

        // Narrow the list: "cookie", Cookie Stroll and Tasted.
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        let clear = app.buttons["Clear search"]
        if clear.exists { clear.tap() }
        search.tap()
        search.typeText("cookie\n")
        for id in ["cookieStroll", "tasted"] {
            let chip = element("parkio.festival.holidays.filter.\(id)")
            XCTAssertTrue(chip.waitForExistence(timeout: timeout))
            chip.tap()
        }

        // Back to the top and add Candlelight's first showtime to My Day.
        for _ in 0..<15 where !element("parkio.festival.holidays.entertainment").isHittable { app.swipeDown() }
        let addShow = app.descendants(matching: .any).matching(NSPredicate(
            format: "label BEGINSWITH 'Add Candlelight'")).firstMatch
        XCTAssertTrue(addShow.waitForExistence(timeout: timeout))
        addShow.tap()
        let firstTime = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]{1,2}:[0-9]{2}.*")).firstMatch
        XCTAssertTrue(firstTime.waitForExistence(timeout: 5), "showtime menu did not open")
        firstTime.tap()

        // Scroll the filtered list: each swipe must return promptly. (The freeze
        // pinned the main thread for 60+ seconds, so this is generous.)
        for direction in ["up", "down", "up"] {
            let started = Date()
            if direction == "up" { app.swipeUp() } else { app.swipeDown() }
            XCTAssertLessThan(Date().timeIntervalSince(started), 10, "scrolling the filtered list stalled the app")
        }
        XCTAssertTrue(search.waitForExistence(timeout: 5), "the app stopped responding")
    }

    /// The notes keyboard closes with Done, and by tapping outside the field.
    func testNotesKeyboardClosesWithDoneAndByTappingOutside() {
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()
        let card = element("parkio.festival.holidays.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()
        let search = app.textFields["parkio.festival.holidays.search"]
        XCTAssertTrue(element("parkio.festival.holidays.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        search.tap()
        search.typeText("Cheese Fondue\n")
        let row = element("parkio.festival.holidays.item")
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        row.tap()
        XCTAssertTrue(element("parkio.festival.item.screen").waitForExistence(timeout: timeout))

        let notes = element("parkio.festival.item.notes")
        for _ in 0..<6 where !(notes.exists && notes.isHittable) { app.swipeUp() }
        XCTAssertTrue(notes.isHittable)

        // Done closes it.
        notes.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "keyboard did not open")
        app.typeText("Worth the line.")
        let done = element("parkio.festival.item.notesDone")
        XCTAssertTrue(done.waitForExistence(timeout: 5), "no Done button above the keyboard")
        done.tap()
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.keyboards.firstMatch)
        wait(for: [closed], timeout: 5)

        // Tapping outside the field closes it too.
        notes.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        // Tap the card heading above the field (the footer can sit under the keyboard).
        let heading = app.staticTexts["My photos"].exists && app.staticTexts["My photos"].isHittable
            ? app.staticTexts["My photos"] : app.staticTexts["Private notes"]
        if heading.exists && heading.isHittable {
            heading.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.25)).tap()
        }
        let closedAgain = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.keyboards.firstMatch)
        wait(for: [closedAgain], timeout: 5)
    }

    // MARK: Wish list and menu groups

    /// The wish list toolbar button opens "My wish list"; a wished item appears
    /// there and its Tasted check toggles.
    func testWishListButtonOpensTheListAndTastedToggles() {
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()
        let card = element("parkio.festival.holidays.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()

        // Wish one item from its screen.
        let search = app.textFields["parkio.festival.holidays.search"]
        XCTAssertTrue(element("parkio.festival.holidays.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        search.tap()
        search.typeText("Cheese Fondue\n")
        let row = element("parkio.festival.holidays.item")
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        row.tap()
        let wished = element("parkio.festival.item.wished")
        XCTAssertTrue(wished.waitForExistence(timeout: timeout))
        if (wished.value as? String) != "on" { wished.tap() }
        app.navigationBars.buttons.firstMatch.tap()

        // The toolbar button is visible without scrolling and opens the list.
        let button = element("parkio.festival.holidays.wishListButton")
        XCTAssertTrue(button.waitForExistence(timeout: timeout), "wish list button missing")
        button.tap()
        XCTAssertTrue(element("parkio.festival.wishlist.screen").waitForExistence(timeout: timeout))
        let tasted = app.descendants(matching: .any).matching(NSPredicate(
            format: "label BEGINSWITH 'Tasted, ' AND label CONTAINS 'Cheese Fondue'")).firstMatch
        XCTAssertTrue(tasted.waitForExistence(timeout: timeout), "the wished item is not on the wish list")
        let before = tasted.value as? String
        tasted.tap()
        XCTAssertNotEqual(tasted.value as? String, before, "Tasted did not toggle")
        tasted.tap()
        XCTAssertEqual(tasted.value as? String, before)

        // Leave things as found: take it off the wish list again.
        app.descendants(matching: .any).matching(identifier: "parkio.festival.wishlist.row").firstMatch.tap()
        let wishedAgain = element("parkio.festival.item.wished")
        XCTAssertTrue(wishedAgain.waitForExistence(timeout: timeout))
        if (wishedAgain.value as? String) == "on" { wishedAgain.tap() }
    }

    /// A booth's menu is grouped under Food, Drinks and Drinks with alcohol, with
    /// Frozen Joffrey's Coffee under Drinks.
    func testYukonBoothShowsThreeGroupsWithFrozenJoffreysCoffeeUnderDrinks() {
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()
        let card = element("parkio.festival.holidays.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()
        let search = app.textFields["parkio.festival.holidays.search"]
        XCTAssertTrue(element("parkio.festival.holidays.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        search.tap()
        search.typeText("Yukon Holiday\n")

        let food = element("parkio.festival.group.food")
        let drinks = element("parkio.festival.group.drinks")
        let alcohol = element("parkio.festival.group.alcohol")
        let coffee = app.descendants(matching: .any).matching(NSPredicate(
            format: "label BEGINSWITH \"Frozen Joffrey's Coffee\"")).firstMatch

        var seen: Set<String> = []
        for _ in 0..<10 {
            if food.exists { seen.insert("food") }
            if drinks.exists { seen.insert("drinks") }
            if alcohol.exists { seen.insert("alcohol") }
            if coffee.exists, drinks.exists { XCTAssertGreaterThan(coffee.frame.minY, drinks.frame.minY, "coffee is above the Drinks heading") }
            if coffee.exists, alcohol.exists { XCTAssertLessThan(coffee.frame.minY, alcohol.frame.minY, "coffee is below the alcohol heading") }
            if seen.count == 3, coffee.exists { break }
            app.swipeUp()
        }
        XCTAssertEqual(seen, ["food", "drinks", "alcohol"], "Yukon should show all three headings")
        XCTAssertTrue(coffee.exists, "Frozen Joffrey's Coffee is missing")
        XCTAssertTrue(alcohol.label.contains("Drinks with alcohol"))
    }
}
