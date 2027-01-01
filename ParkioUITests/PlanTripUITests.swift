import XCTest

/// Planning a day ahead, adding from "See All", and the two lists that were wrong at
/// Disneyland: restaurants among the rides, and the ride card that opened ThemeParks.wiki.
final class PlanTripUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 20

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        // The showtimes stub also gives My Day a throwaway file, so every run starts empty.
        app.launchArguments += ["-parkio-uitests", "-parkio-suppress-location", "-parkio-stub-showtimes",
                                "-com.disneytracker.lastActiveParkId", "disneyland"]
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tapWhenReady(_ element: XCUIElement, _ what: String,
                              file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(what) is missing", file: file, line: line)
        element.tap()
    }

    /// Until the element has kept its place for a second (at most ten).
    private func waitUntilStill(_ element: XCUIElement) {
        var last: CGRect?
        for _ in 0..<10 {
            let now: CGRect? = (try? element.snapshot())?.frame
            if let now, now == last { return }
            last = now
            _ = XCTWaiter.wait(for: [expectation(description: "a second passes")], timeout: 1)
        }
    }

    private func openAllAttractions(searching text: String) {
        let seeAll = app.buttons["See All"].firstMatch
        let search = app.textFields.matching(identifier: "parkio.attractions.search").firstMatch
        XCTAssertTrue(seeAll.waitForExistence(timeout: timeout))
        // Home grows as its live sections load, and a tap can land on what moved under it
        // (the My Plan shortcut sits just above). Wait for the button to hold still, and
        // start again from Home if the tap still went elsewhere.
        for _ in 0..<3 where !search.exists {
            app.tabBars.buttons["Home"].tap()
            for _ in 0..<8 where !(seeAll.exists && seeAll.isHittable) { app.swipeUp() }
            waitUntilStill(seeAll)
            if seeAll.exists { seeAll.tap() }
            _ = search.waitForExistence(timeout: 8)
        }
        XCTAssertTrue(search.exists, "attraction search is missing")
        // A tap while the screen is still sliding in is lost, so tap until the field has the keyboard.
        let focused = NSPredicate(format: "hasKeyboardFocus == true")
        for _ in 0..<4 where !focused.evaluate(with: search) {
            search.tap()
            _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: focused, object: search)], timeout: 4)
        }
        search.typeText(text + "\n")
    }

    // MARK: Add Item

    func testTheRidePickerHasNoRestaurantsAndFoodHasThem() {
        app.tabBars.buttons["My Day"].tap()
        tapWhenReady(element("parkio.myday.add"), "the add button")

        tapWhenReady(element("parkio.myday.select"), "Select a ride")
        let search = app.searchFields.firstMatch
        tapWhenReady(search, "ride search")
        let choices = app.descendants(matching: .any).matching(identifier: "parkio.plan.choice")
        search.typeText("Space")
        XCTAssertTrue(choices.firstMatch.waitForExistence(timeout: timeout), "Space Mountain is not a ride here")
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "Carnation")
        wait(for: [expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: choices)], timeout: timeout)

        // The same search under Food & Drink finds it.
        app.terminate()
        app.launch()
        app.tabBars.buttons["My Day"].tap()
        tapWhenReady(element("parkio.myday.add"), "the add button")
        tapWhenReady(app.buttons["Food & Drink"].firstMatch, "the food type")
        XCTAssertTrue(app.staticTexts["Select a restaurant…"].waitForExistence(timeout: timeout))
        element("parkio.myday.select").tap()
        let foodSearch = app.searchFields.firstMatch
        tapWhenReady(foodSearch, "restaurant search")
        foodSearch.typeText("Carnation")
        let cafe = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == 'parkio.plan.choice' AND label == 'Carnation Café'")).firstMatch
        tapWhenReady(cafe, "Carnation Café")
        tapWhenReady(app.navigationBars.buttons["Add"].firstMatch, "Add")
        XCTAssertTrue(app.staticTexts["Carnation Café"].waitForExistence(timeout: timeout), "not on My Day")

        // The icon on a food row works too.
        let icon = element("parkio.myday.log")
        XCTAssertEqual(icon.label, "Mark Carnation Café done")
        icon.tap()
        expectLabel("Carnation Café, done. Undo", on: icon)
    }

    /// Disneyland is covered above; these are the other parks, each with one of its restaurants.
    func testTheRidePickerHasNoRestaurantsInTheOtherParks() {
        let parks = [("magic-kingdom", "Columbia"), ("epcot", "Le Cellier"), ("hollywood-studios", "Sci-Fi"),
                     ("animal-kingdom", "Satu"), ("california-adventure", "Lamplight")]
        for (park, restaurant) in parks {
            app.terminate()
            app.launchArguments[app.launchArguments.count - 1] = park
            app.launch()
            app.tabBars.buttons["My Day"].tap()
            tapWhenReady(element("parkio.myday.add"), "the add button in \(park)")
            tapWhenReady(element("parkio.myday.select"), "Select a ride in \(park)")
            let choices = app.descendants(matching: .any).matching(identifier: "parkio.plan.choice")
            XCTAssertTrue(choices.firstMatch.waitForExistence(timeout: timeout), "no rides in \(park)")
            let search = app.searchFields.firstMatch
            tapWhenReady(search, "ride search in \(park)")
            search.typeText(restaurant)
            wait(for: [expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: choices)], timeout: timeout)
            // The search did run: the list says there is nothing by that name.
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", restaurant))
                .firstMatch.waitForExistence(timeout: timeout), "no empty search result in \(park)")
        }
    }

    private func expectLabel(_ label: String, on element: XCUIElement) {
        wait(for: [expectation(for: NSPredicate(format: "label == %@", label), evaluatedWith: element)], timeout: timeout)
    }

    // MARK: Logging

    private func addSpaceMountainToToday() {
        app.tabBars.buttons["My Day"].tap()
        tapWhenReady(element("parkio.myday.add"), "the add button")
        tapWhenReady(element("parkio.myday.select"), "Select a ride")
        tapWhenReady(app.searchFields.firstMatch, "ride search")
        app.searchFields.firstMatch.typeText("Space Mountain")
        tapWhenReady(element("parkio.plan.choice"), "Space Mountain")
        tapWhenReady(app.navigationBars.buttons["Add"].firstMatch, "Add")
        XCTAssertTrue(element("parkio.myday.log").waitForExistence(timeout: timeout), "the ticket is not a button")
    }

    func testTheTicketLogsTheRideAndUndoesIt() {
        addSpaceMountainToToday()
        let ticket = element("parkio.myday.log")
        XCTAssertEqual(ticket.label, "Log Space Mountain")
        XCTAssertGreaterThanOrEqual(ticket.frame.width, 44)
        XCTAssertGreaterThanOrEqual(ticket.frame.height, 44)

        ticket.tap()
        expectLabel("Space Mountain, logged. Undo", on: ticket)
        XCTAssertEqual(element("parkio.myday.logged").label, "Logged")

        ticket.tap()
        expectLabel("Log Space Mountain", on: ticket)
        XCTAssertFalse(element("parkio.myday.logged").exists)
    }

    func testLoggingOnTheMapMarksTheMyDayRideLogged() {
        addSpaceMountainToToday()
        tapWhenReady(app.buttons["Show on Map"].firstMatch, "Show on Map")
        let log = element("parkio.map.logRide")
        XCTAssertTrue(log.waitForExistence(timeout: timeout), "Log Ride is missing on the map")
        XCTAssertEqual(log.label, "Log Ride")
        log.tap()
        expectLabel("Log Again", on: log)

        app.tabBars.buttons["My Day"].tap()
        expectLabel("Space Mountain, logged. Undo", on: element("parkio.myday.log"))
        element("parkio.myday.log").tap()
        expectLabel("Log Space Mountain", on: element("parkio.myday.log"))
    }

    // MARK: See All

    func testAddToMyDayFromSeeAll() {
        openAllAttractions(searching: "Space Mountain")
        tapWhenReady(element("parkio.attraction.addToMyDay.Space Mountain"), "the add button on the row")
        tapWhenReady(app.buttons["Add to Today"].firstMatch, "Add to Today")
        app.tabBars.buttons["My Day"].tap()
        XCTAssertTrue(app.staticTexts["Space Mountain"].waitForExistence(timeout: timeout))
    }

    func testTappingTheRideCardStaysInTheApp() {
        openAllAttractions(searching: "Space Mountain")
        tapWhenReady(element("parkio.attraction.row"), "Space Mountain")
        tapWhenReady(app.staticTexts["Not yet ridden"].firstMatch, "Not yet ridden")
        XCTAssertFalse(app.wait(for: .runningBackground, timeout: 4), "tapping the card left the app")
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertTrue(element("parkio.detail.addToMyDay").exists)
        XCTAssertTrue(element("parkio.showtimes.attribution").exists, "the ThemeParks.wiki credit is gone")
    }

    // MARK: A day ahead

    func testPlanADayWithARideFoodAShowAndAShop() {
        app.tabBars.buttons["My Day"].tap()
        tapWhenReady(element("parkio.plan.addDay"), "Plan a day")
        // The sheet opens on tomorrow at the park on screen.
        tapWhenReady(element("parkio.plan.saveDate"), "Plan")
        XCTAssertTrue(element("parkio.plan.title").waitForExistence(timeout: timeout), "the planned day did not open")
        XCTAssertTrue(app.staticTexts["Disneyland"].exists)

        tapWhenReady(element("parkio.plan.browse"), "Add rides, food, shows & shops")
        addFromBrowse("Space Mountain", kind: "Rides")
        addFromBrowse("Carnation Café", kind: "Food")
        addFromBrowse("Enchanted Tiki Room", kind: "Shows")
        addFromBrowse("Candy Palace and Candy Kitchen", kind: "Shops")
        app.navigationBars.buttons["Done"].firstMatch.tap()

        for title in ["Space Mountain", "Carnation Café", "Enchanted Tiki Room", "Candy Palace and Candy Kitchen"] {
            let row = app.staticTexts[title].firstMatch
            for _ in 0..<4 where !row.exists { app.swipeUp() }
            XCTAssertTrue(row.waitForExistence(timeout: timeout), "\(title) is not on the day")
        }

        // Nothing can be logged before the day, and the ride's row says when it can.
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Log it on '")).firstMatch.exists,
                      "the ride doesn't say when it can be logged")
        XCTAssertFalse(element("parkio.myday.log").exists, "a planned item can be logged ahead of its day")

        // Today stays empty, and the card's credit link doesn't take taps from the card.
        app.swipeDown(); app.swipeDown()
        tapWhenReady(element("parkio.plan.title"), "the day's title")
        XCTAssertEqual(app.state, .runningForeground)
        tapWhenReady(element("parkio.plan.day.today"), "Today")
        XCTAssertTrue(app.staticTexts["Build your day"].waitForExistence(timeout: timeout),
                      "the planned items leaked into today")

        // The new day is offered from the attraction list too.
        app.tabBars.buttons["Home"].tap()
        openAllAttractions(searching: "Matterhorn")
        tapWhenReady(element("parkio.attraction.addToMyDay.Matterhorn Bobsleds"), "the add button on the row")
        XCTAssertTrue(app.buttons["Add to Today"].waitForExistence(timeout: timeout))
        let days = app.buttons.matching(NSPredicate(
            format: "label BEGINSWITH 'Add to ' AND NOT label IN {'Add to Today', 'Add to another day…'} AND NOT label CONTAINS 'My Day'"))
        XCTAssertEqual(days.count, 1, "one entry for the planned day")
    }

    /// The row of days is wider than the screen from the third one on, and the day that was
    /// just planned is the one to see.
    func testTheRowOfDaysScrollsToTheNewDay() {
        app.tabBars.buttons["My Day"].tap()
        let screen = app.windows.firstMatch.frame
        for months in 0..<3 {
            tapWhenReady(element("parkio.plan.addDay"), "Plan a day")
            for _ in 0..<months { tapWhenReady(app.buttons["Next Month"].firstMatch, "Next Month") }
            if months > 0 {
                tapWhenReady(app.buttons.matching(NSPredicate(format: "label ENDSWITH ' 15'")).firstMatch, "the 15th")
            }
            tapWhenReady(element("parkio.plan.saveDate"), "Plan")
            let chip = app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH 'parkio.plan.day.2' AND selected == true")).firstMatch
            XCTAssertTrue(chip.waitForExistence(timeout: timeout), "the new day isn't selected")
            waitUntilStill(chip)
            XCTAssertGreaterThanOrEqual(chip.frame.minX, screen.minX, "day \(months + 1) starts off the screen")
            XCTAssertLessThanOrEqual(chip.frame.maxX, screen.maxX, "day \(months + 1) ends off the screen")
        }
    }

    /// Restaurants have no live status, so their list counts places and has no "Open only".
    func testTheDiningListCountsPlacesNotRides() {
        openAllAttractions(searching: "Caf")
        let count = element("parkio.attractions.count")
        XCTAssertTrue(count.label.hasSuffix("rides open"), "the ride count is gone: \(count.label)")
        XCTAssertTrue(element("parkio.attractions.openOnly").exists)
        tapWhenReady(element("parkio.attractions.category.dining"), "Dining")
        XCTAssertTrue(app.navigationBars["Dining"].waitForExistence(timeout: timeout), "the title still says All Attractions")
        XCTAssertTrue(count.label.hasSuffix("places") || count.label.hasSuffix("place"), "not a count of places: \(count.label)")
        XCTAssertFalse(element("parkio.attractions.openOnly").exists)
    }

    /// The next January 6, planned like a real trip, then the app is killed and opened again.
    func testAPlannedJanuary6SurvivesAForceQuit() throws {
        app.terminate()
        app.launchArguments += ["-parkio-myday-file", UUID().uuidString]
        app.launch()

        let calendar = Calendar(identifier: .gregorian)
        let tomorrow = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: Date()))
        let trip = try XCTUnwrap(calendar.nextDate(after: Date(), matching: DateComponents(month: 1, day: 6),
                                                   matchingPolicy: .nextTime))
        let from = calendar.dateComponents([.year, .month], from: tomorrow)
        let to   = calendar.dateComponents([.year, .month], from: trip)
        let months = (to.year! - from.year!) * 12 + to.month! - from.month!
        let tripChip = element("parkio.plan.day.\(to.year!)-01-06")

        app.tabBars.buttons["My Day"].tap()
        tapWhenReady(element("parkio.plan.addDay"), "Plan a day")
        for _ in 0..<months { tapWhenReady(app.buttons["Next Month"].firstMatch, "Next Month") }
        tapWhenReady(app.buttons.matching(NSPredicate(format: "label ENDSWITH 'January 6'")).firstMatch, "January 6")
        tapWhenReady(element("parkio.plan.saveDate"), "Plan")
        XCTAssertTrue(tripChip.waitForExistence(timeout: timeout), "January 6 was not planned")

        tapWhenReady(element("parkio.plan.browse"), "Add rides, food, shows & shops")
        let titles = ["Space Mountain", "Carnation Café", "Enchanted Tiki Room", "The Star Trader"]
        for (title, kind) in zip(titles, ["Rides", "Food", "Shows", "Shops"]) { addFromBrowse(title, kind: kind) }

        // Killed with the list still open, as a force quit would find it.
        app.terminate()
        app.launch()
        app.tabBars.buttons["My Day"].tap()
        XCTAssertTrue(app.staticTexts["Build your day"].waitForExistence(timeout: timeout),
                      "the trip's items are on today")
        tapWhenReady(tripChip, "January 6 after the relaunch")
        for title in titles {
            let row = app.staticTexts[title].firstMatch
            for _ in 0..<4 where !row.exists { app.swipeUp() }
            XCTAssertTrue(row.waitForExistence(timeout: timeout), "\(title) was lost")
        }
    }

    private func addFromBrowse(_ name: String, kind: String) {
        tapWhenReady(app.segmentedControls.buttons[kind].firstMatch, kind)
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'parkio.plan.browseRow' AND label == %@", name)).firstMatch
        // Short drags that stop dead: a swipe's momentum can carry the row past the screen.
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.80))
        let to   = app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.40))
        // A row the list has made but not scrolled in yet exists, and asking whether that one is
        // hittable ends the test ("Activation point invalid"). So first: is it on the screen?
        let screen = app.windows.firstMatch.frame.insetBy(dx: 0, dy: 40)
        func isOnScreen() -> Bool {
            guard row.exists, let frame = (try? row.snapshot())?.frame, !frame.isEmpty else { return false }
            return screen.contains(CGPoint(x: frame.midX, y: frame.midY)) && row.isHittable
        }
        for _ in 0..<20 where !isOnScreen() {
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .fast, thenHoldForDuration: 0.2)
        }
        tapWhenReady(row, name)
        let added = expectation(for: NSPredicate(format: "value == 'Added'"), evaluatedWith: row)
        wait(for: [added], timeout: timeout)
    }
}
