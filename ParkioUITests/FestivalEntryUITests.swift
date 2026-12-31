import XCTest

/// The festival card on the EPCOT home screen, the smaller link on the EPCOT dining
/// list and the screens behind them, with the sample festival on
/// (`-parkio-sample-festival`), so they run whatever the date.
final class FestivalEntryUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 15

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-parkio-sample-festival"]
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    func testEpcotHomeShowsTheFestivalCardAndItOpensTheFestivalScreen() {
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()

        let card = element("parkio.festival.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout), "Festival card missing on the EPCOT home screen")
        XCTAssertTrue(card.label.contains("Festival of the Holidays"))
        card.tap()

        XCTAssertTrue(element("parkio.festival.entertainment").waitForExistence(timeout: timeout),
                      "The festival screen did not open")
    }

    func testSearchOpensAnItemAndWishedCanBeToggled() {
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()

        let card = element("parkio.festival.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()

        // The field sits below the entertainment cards in a lazy list, so it
        // only exists once it has been scrolled near.
        let search = app.textFields["parkio.festival.search"]
        XCTAssertTrue(element("parkio.festival.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        XCTAssertTrue(search.exists && search.isHittable, "Search field missing")
        search.tap()
        search.typeText("Cheese Fondue")

        let showing = element("parkio.festival.showing")
        XCTAssertTrue(showing.waitForExistence(timeout: timeout))
        let narrowed = NSPredicate(format: "label BEGINSWITH 'Showing 1 of'")
        wait(for: [expectation(for: narrowed, evaluatedWith: showing)], timeout: timeout)

        search.typeText("\n")
        let row = element("parkio.festival.item")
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

        let link = element("parkio.festival.entry")
        XCTAssertTrue(link.waitForExistence(timeout: timeout), "Festival link missing on the dining list")
        link.tap()
        XCTAssertTrue(element("parkio.festival.entertainment").waitForExistence(timeout: timeout))
    }

    /// Regression: adding a Candlelight showtime to My Day and then scrolling the
    /// filtered food list used to freeze the app for 30+ seconds.
    func testAddingAShowtimeThenScrollingTheFilteredListStaysResponsive() {
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()
        let card = element("parkio.festival.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()

        let search = app.textFields["parkio.festival.search"]
        XCTAssertTrue(element("parkio.festival.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        XCTAssertTrue(search.exists && search.isHittable, "Search field missing")

        // Taste one item first, so the Tasted filter has something to show.
        search.tap()
        search.typeText("Coffee-Mocha\n")
        let row = element("parkio.festival.item")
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
        for id in ["trail", "tasted"] {
            let chip = element("parkio.festival.filter.\(id)")
            XCTAssertTrue(chip.waitForExistence(timeout: timeout))
            chip.tap()
        }

        // Back to the top and add Candlelight's first showtime to My Day.
        for _ in 0..<15 where !element("parkio.festival.entertainment").isHittable { app.swipeDown() }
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
        let card = element("parkio.festival.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()
        let search = app.textFields["parkio.festival.search"]
        XCTAssertTrue(element("parkio.festival.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        search.tap()
        search.typeText("Cheese Fondue\n")
        let row = element("parkio.festival.item")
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
        let card = element("parkio.festival.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()

        // Wish one item from its screen.
        let search = app.textFields["parkio.festival.search"]
        XCTAssertTrue(element("parkio.festival.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        search.tap()
        search.typeText("Cheese Fondue\n")
        let row = element("parkio.festival.item")
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        row.tap()
        let wished = element("parkio.festival.item.wished")
        XCTAssertTrue(wished.waitForExistence(timeout: timeout))
        if (wished.value as? String) != "on" { wished.tap() }
        app.navigationBars.buttons.firstMatch.tap()

        // The toolbar button is visible without scrolling and opens the list.
        let button = element("parkio.festival.wishListButton")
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
        let card = element("parkio.festival.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()
        let search = app.textFields["parkio.festival.search"]
        XCTAssertTrue(element("parkio.festival.entertainment").waitForExistence(timeout: timeout))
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

    // MARK: After a festival

    /// What a guest saved during a festival is still theirs when it is over: its card and
    /// link are gone, and Profile ▸ Past festivals has the item, with its toggles.
    func testSavedItemsAreInPastFestivalsOnceTheFestivalIsOver() {
        // During the festival: wish one item.
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()
        let card = element("parkio.festival.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()
        let search = app.textFields["parkio.festival.search"]
        XCTAssertTrue(element("parkio.festival.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        search.tap()
        search.typeText("Pani Puri\n")
        let row = element("parkio.festival.item")
        XCTAssertTrue(row.waitForExistence(timeout: timeout))
        row.tap()
        let wished = element("parkio.festival.item.wished")
        XCTAssertTrue(wished.waitForExistence(timeout: timeout))
        if (wished.value as? String) != "on" { wished.tap() }

        // Over: the app as shipped, where the holidays are gone. Another festival may be on,
        // with nothing wished at it.
        app.terminate()
        app = XCUIApplication()
        app.launchArguments = ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Profile"].waitForExistence(timeout: timeout))
        let next = element("parkio.festival.homeCard")
        if next.waitForExistence(timeout: 5) {
            XCTAssertFalse(next.label.contains("Festival of the Holidays"), "the holiday card is left on Home")
        }
        XCTAssertFalse(element("parkio.festival.homeWishLink").exists)

        app.tabBars.buttons["Profile"].tap()
        let past = element("parkio.profile.pastFestivals")
        XCTAssertTrue(past.waitForExistence(timeout: timeout), "Past festivals is missing from Profile")
        past.tap()
        let saved = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == 'parkio.pastFestivals.item' AND label CONTAINS 'Pani Puri'")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: timeout), "the saved item is not in Past festivals")
        saved.tap()

        // Same item screen, still editable; leave things as found.
        let stillWished = element("parkio.festival.item.wished")
        XCTAssertTrue(stillWished.waitForExistence(timeout: timeout))
        XCTAssertEqual(stillWished.value as? String, "on")
        stillWished.tap()
        XCTAssertEqual(stillWished.value as? String, "off")
        XCTAssertTrue(element("parkio.festival.item.screen").exists, "clearing the last thing saved closed the screen")
    }

    // MARK: The app as shipped

    /// Whether Festival of the Arts 2027 is offered today: Dec 29, 2026 through Mar 1, 2027
    /// in Orlando.
    private var artsIsShown: Bool {
        var orlando = Calendar(identifier: .gregorian)
        orlando.timeZone = TimeZone(identifier: "America/New_York")!
        let from = orlando.date(from: DateComponents(year: 2026, month: 12, day: 29))!
        let to = orlando.date(from: DateComponents(year: 2027, month: 3, day: 2))!
        return (from..<to).contains(Date())
    }

    /// The Arts has the holidays' place on EPCOT Home, and a dish on its menu can be found,
    /// opened and wished. Outside its dates there is no card.
    func testFestivalOfTheArtsIsOnHomeWithItsMenu() {
        app.launchArguments = ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location"]
        app.launch()
        let card = element("parkio.festival.homeCard")
        guard artsIsShown else {
            XCTAssertTrue(app.tabBars.buttons["Profile"].waitForExistence(timeout: timeout))
            XCTAssertFalse(card.waitForExistence(timeout: 5), "a festival card outside its dates")
            return
        }
        XCTAssertTrue(card.waitForExistence(timeout: timeout), "Festival of the Arts card missing")
        XCTAssertTrue(card.label.contains("Festival of the Arts"), card.label)
        card.tap()

        let search = app.textFields["parkio.festival.search"]
        XCTAssertTrue(search.waitForExistence(timeout: timeout), "the festival screen did not open")
        XCTAssertFalse(element("parkio.festival.entertainment").exists, "an empty Entertainment heading")
        for _ in 0..<15 where !search.isHittable { app.swipeUp() }
        search.tap()
        search.typeText("Enchanted Rose\n")
        let row = element("parkio.festival.item")
        XCTAssertTrue(row.waitForExistence(timeout: timeout), "Enchanted Rose is not listed")
        XCTAssertTrue(row.label.contains("$6.99"), row.label)
        row.tap()

        XCTAssertTrue(element("parkio.festival.item.screen").waitForExistence(timeout: timeout))
        let wished = element("parkio.festival.item.wished")
        XCTAssertTrue(wished.waitForExistence(timeout: timeout))
        let before = wished.value as? String
        wished.tap()
        XCTAssertNotEqual(wished.value as? String, before, "Wished did not toggle")
        wished.tap()   // leave the saved state as it was
        XCTAssertEqual(wished.value as? String, before)
    }

    /// The dining list links to the Arts while it is shown, and to nothing otherwise.
    func testDiningListLinksToTheArtsOnlyWhileItIsShown() {
        app.launchArguments = ["-parkio-uitests", "-parkio-open-epcot-dining", "-parkio-suppress-location"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Akershus Royal Banquet Hall"].firstMatch.waitForExistence(timeout: timeout))
        let link = element("parkio.festival.entry")
        XCTAssertEqual(link.exists, artsIsShown)
        if artsIsShown { XCTAssertTrue(link.label.contains("Festival of the Arts"), link.label) }
    }
}
