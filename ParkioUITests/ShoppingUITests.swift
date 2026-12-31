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
        XCTAssertTrue(row.waitForExistence(timeout: timeout), "\(shop) is missing")
        // A tap while the keyboard is still going away is lost.
        for _ in 0..<3 where !add.exists {
            if row.isHittable { row.tap() }
            _ = add.waitForExistence(timeout: 6)
        }
        XCTAssertTrue(add.exists, "no Add to My Day for \(shop)")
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

    private func shoot(_ name: String) {
        sleep(1)
        let image = XCUIScreen.main.screenshot().image
        let size = CGSize(width: 402, height: 402 * image.size.height / image.size.width)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1.25
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        var rest = Substring(small.jpegData(compressionQuality: 0.5)!.base64EncodedString()), n = 0
        while !rest.isEmpty { print("SHOT \(name) \(n) \(rest.prefix(4000))"); rest = rest.dropFirst(4000); n += 1 }
    }
    func testZPictures() {
        for (mode, extra) in [("light", [String]()), ("dark", []), ("big", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])] {
            for (park, shop) in [("disneyland", "Droid Depot"), ("california-adventure", "Trolley Treats"), ("magic-kingdom", "Memento Mori"), ("animal-kingdom", "Windtraders")] {
                if mode != "light" && park != "disneyland" { continue }
                app = XCUIApplication()
                app.launchArguments = ["-parkio-uitests", "-parkio-suppress-location", "-parkio-stub-showtimes", "-hasSeenSmartExplanation", "YES",
                    "-com.disneytracker.lastActiveParkId", park, "-com.disneytracker.appearanceMode", mode == "dark" ? "dark" : "light"] + extra
                app.launch()
                openShopping(park); shoot("\(mode)_\(park)_list")
                app.swipeUp(); shoot("\(mode)_\(park)_list2")
                for _ in 0..<4 { app.swipeDown() }
                search(shop); shoot("\(mode)_\(park)_shop")
                element("parkio.shop.addToMyDay").tap(); tapWhenReady(app.buttons["Add to Today"].firstMatch, "today"); shoot("\(mode)_\(park)_added")
                app.navigationBars.buttons["Done"].firstMatch.tap(); app.tabBars.buttons["My Day"].tap(); shoot("\(mode)_\(park)_myday")
            }
        }
    }
}
