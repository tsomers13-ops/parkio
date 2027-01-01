import XCTest

/// Shopping on Home lists shops in all six parks, and a shop can go on My Day.
final class ShoppingUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 20

    override func setUp() { continueAfterFailure = false }

    private func launch(_ park: String, _ extra: [String] = []) {
        app = XCUIApplication()
        // The showtimes stub also gives My Day a throwaway file, so every run starts empty.
        app.launchArguments = ["-parkio-uitests", "-parkio-suppress-location", "-parkio-stub-showtimes",
                               "-hasSeenSmartExplanation", "YES", "-com.disneytracker.lastActiveParkId", park] + extra
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tapWhenReady(_ element: XCUIElement, _ what: String) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(what) is missing")
        element.tap()
    }

    /// On screen above the tab bar, and holding still: Home grows while its live sections load.
    private func bringIntoView(_ element: XCUIElement) {
        _ = element.waitForExistence(timeout: timeout)
        for _ in 0..<25 where !(element.exists && element.isHittable && element.frame.maxY < app.frame.height - 120) {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.75))
            from.press(forDuration: 0.05,
                       thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.45)),
                       withVelocity: .fast, thenHoldForDuration: 0.2)
        }
        var last = CGRect.null
        for _ in 0..<10 where element.exists && element.frame != last { last = element.frame; sleep(1) }
    }

    /// Home's Shopping button. Tried again if the tap was lost.
    private func openShopping(_ park: String) {
        let button = app.buttons["parkio.home.shopping"].firstMatch
        let title = app.navigationBars["Shopping"]
        for _ in 0..<3 where !title.exists {
            bringIntoView(button)
            if button.exists && button.isHittable { button.tap() }
            _ = title.waitForExistence(timeout: 8)
        }
        XCTAssertTrue(title.exists, "Shopping did not open in \(park)")
    }

    private func search(_ shop: String) {
        let field = app.searchFields.firstMatch
        for _ in 0..<3 where !field.exists { app.swipeDown() }
        tapWhenReady(field, "shop search")
        field.typeText(shop + "\n")
        let row = app.buttons.matching(identifier: "parkio.shopping.row")
            .matching(NSPredicate(format: "label CONTAINS %@", shop)).firstMatch
        let add = element("parkio.shop.addToMyDay")
        // Taps the middle of the row, which is blank for a shop with a short name.
        tapWhenReady(row, shop)
        XCTAssertTrue(add.waitForExistence(timeout: timeout), "no Add to My Day for \(shop)")
    }

    /// The way in from Home is testADisneylandShopGoesOnAnotherDay's.
    func testEveryParkListsItsShopsAndOneGoesOnToday() {
        let parks = [("disneyland", "Candy Palace"), ("california-adventure", "Elias & Co."),
                     ("magic-kingdom", "Memento Mori"), ("animal-kingdom", "Windtraders"),
                     ("epcot", "Creations Shop"), ("hollywood-studios", "Droid Depot")]
        for (park, shop) in parks {
            launch(park, ["-parkio-open-shopping"])
            XCTAssertTrue(app.navigationBars["Shopping"].waitForExistence(timeout: timeout), "Shopping did not open")
            XCTAssertTrue(app.buttons.matching(identifier: "parkio.shopping.row").firstMatch
                .waitForExistence(timeout: timeout), "no shops in \(park)")
            search(shop)
            element("parkio.shop.addToMyDay").tap()
            tapWhenReady(app.buttons["Add to Today"].firstMatch, "Add to Today in \(park)")
            let button = element("parkio.shop.addToMyDay")
            wait(for: [expectation(for: NSPredicate(format: "label ENDSWITH 'on My Day'"), evaluatedWith: button)],
                 timeout: timeout)
            app.navigationBars.buttons["Done"].firstMatch.tap()
            app.tabBars.buttons["My Day"].tap()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", shop)).firstMatch
                .waitForExistence(timeout: timeout), "\(shop) is not on My Day")
            app.terminate()
        }
    }

    /// The trip this is for: a Disneyland shop on a day to come, not on today.
    func testADisneylandShopGoesOnAnotherDay() {
        launch("disneyland")
        openShopping("disneyland")
        search("Star Trader")
        element("parkio.shop.addToMyDay").tap()
        tapWhenReady(app.buttons["Add to another day…"].firstMatch, "Add to another day")
        tapWhenReady(element("parkio.plan.saveDate"), "Add")        // the sheet opens on tomorrow
        XCTAssertTrue(element("parkio.shop.addToMyDay").waitForExistence(timeout: timeout))
        app.navigationBars.buttons["Done"].firstMatch.tap()

        app.tabBars.buttons["My Day"].tap()
        XCTAssertTrue(app.staticTexts["Build your day"].waitForExistence(timeout: timeout), "the shop is on today")
        tapWhenReady(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'parkio.plan.day.2'")).firstMatch,
                     "the planned day")
        let row = app.staticTexts["The Star Trader"].firstMatch
        for _ in 0..<4 where !row.exists { app.swipeUp() }
        XCTAssertTrue(row.waitForExistence(timeout: timeout), "the shop is not on the planned day")
    }

    /// My Day's own add page, in every park. A day to come is in PlanTripUITests.
    func testTheAddPageAddsAShopInEveryPark() {
        let parks = [("disneyland", "Candy Palace and Candy Kitchen"), ("california-adventure", "Elias & Co."),
                     ("magic-kingdom", "Memento Mori"), ("animal-kingdom", "Windtraders"),
                     ("epcot", "Creations Shop"), ("hollywood-studios", "Mickey's of Hollywood")]
        for (park, shop) in parks {
            launch(park)
            app.tabBars.buttons["My Day"].tap()
            tapWhenReady(app.buttons["Browse rides, food, shows & shops"].firstMatch, "the add page in \(park)")
            tapWhenReady(app.segmentedControls.buttons["Shops"].firstMatch, "Shops")
            let rows = app.descendants(matching: .any).matching(identifier: "parkio.plan.browseRow")
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: timeout), "no shops in \(park)")
            tapWhenReady(app.searchFields.firstMatch, "search")
            app.searchFields.firstMatch.typeText(shop)
            let row = rows.matching(NSPredicate(format: "label == %@", shop)).firstMatch
            tapWhenReady(row, shop)
            wait(for: [expectation(for: NSPredicate(format: "value == 'Added'"), evaluatedWith: row)], timeout: timeout)
            app.terminate()
        }
    }

    /// Add Item's Shopping takes a shop from the list and something to buy there.
    func testAddItemTakesAShopAndAThingToBuy() {
        launch("disneyland")
        app.tabBars.buttons["My Day"].tap()
        tapWhenReady(element("parkio.myday.add"), "the add button")
        tapWhenReady(app.buttons["Shopping"].firstMatch, "the Shopping type")
        XCTAssertTrue(app.staticTexts["Select a shop…"].waitForExistence(timeout: timeout))
        let field = element("parkio.myday.buy")
        tapWhenReady(field, "Something to buy")
        field.typeText("Ears")
        element("parkio.myday.select").tap()
        tapWhenReady(app.searchFields.firstMatch, "shop search")
        app.searchFields.firstMatch.typeText("Star Trader")
        tapWhenReady(app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == 'parkio.plan.choice' AND label BEGINSWITH 'The Star Trader'")).firstMatch, "The Star Trader")
        tapWhenReady(app.navigationBars.buttons["Add"].firstMatch, "Add")
        XCTAssertTrue(app.staticTexts["Ears at The Star Trader"].waitForExistence(timeout: timeout), "not on My Day")
    }

    /// Most shops have no map pin. Tapping one in Home's My Day card opens My Day, not a map
    /// with nothing selected.
    func testAShopWithoutAPinOpensMyDayFromHome() {
        let file = ["-parkio-myday-file", "shopping-\(UUID().uuidString)"]
        launch("disneyland", ["-parkio-open-shopping"] + file)
        search("Star Trader")
        element("parkio.shop.addToMyDay").tap()
        tapWhenReady(app.buttons["Add to Today"].firstMatch, "Add to Today")
        let added = expectation(for: NSPredicate(format: "label ENDSWITH 'on My Day'"),
                                evaluatedWith: element("parkio.shop.addToMyDay"))
        wait(for: [added], timeout: timeout)
        app.terminate()

        launch("disneyland", file)
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Star Trader'")).firstMatch
        bringIntoView(card)
        tapWhenReady(card, "the shop in Home's My Day card")
        let myDay = app.tabBars.buttons["My Day"]
        wait(for: [expectation(for: NSPredicate(format: "selected == true"), evaluatedWith: myDay)], timeout: timeout)
    }
}
