import XCTest

/// Shopping on Home lists shops in all six parks, and a shop can go on My Day.
final class ShoppingPicturesUITests: XCTestCase {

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
    func skipEveryParkListsItsShopsAndOneGoesOnToday() {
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


    private func shoot(_ name: String) {
        sleep(1)
        let image = XCUIScreen.main.screenshot().image
        let size = CGSize(width: 402, height: 402 * image.size.height / image.size.width)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1.25
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        var rest = Substring(small.jpegData(compressionQuality: 0.5)!.base64EncodedString()), n = 0
        while !rest.isEmpty { print("SHOT \(name) \(n) \(rest.prefix(4000))"); rest = rest.dropFirst(4000); n += 1 }
    }
    func testPictures() {
        continueAfterFailure = true
        let big = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        for (mode, extra) in [("light", [String]()), ("dark", []), ("big", big), ("bigdark", big)] {
            launch("epcot", ["-parkio-stub-ratings", "-parkio-old-stars", "pics-\(UUID().uuidString)",
                             "-com.disneytracker.appearanceMode", mode.contains("dark") ? "dark" : "light"] + extra)
            XCTAssertTrue(element("parkio.oldStars.title").waitForExistence(timeout: timeout)); shoot(mode + "_q1")
            if mode.hasPrefix("big") { for i in 2...4 { app.swipeUp(); shoot(mode + "_q\(i)") } }
            app.terminate()
        }
        for (mode, park, extra) in [("light", "disneyland", [String]()), ("dark", "animal-kingdom", []), ("big", "disneyland", big)] {
            launch(park, ["-com.disneytracker.appearanceMode", mode.contains("dark") ? "dark" : "light"] + extra)
            app.tabBars.buttons["My Day"].tap(); sleep(2); shoot(mode + "_1empty")
            tapWhenReady(element("parkio.plan.addDay"), "Plan a day")
            tapWhenReady(element("parkio.plan.saveDate"), "Plan")
            _ = element("parkio.plan.title").waitForExistence(timeout: timeout); shoot(mode + "_2day")
            for _ in 0..<4 where !element("parkio.plan.browse").isHittable { app.swipeUp() }
            tapWhenReady(element("parkio.plan.browse"), "browse"); sleep(1); shoot(mode + "_3rides")
            for (i, kind) in ["Characters", "Shops"].enumerated() {
                tapWhenReady(app.segmentedControls.buttons[kind].firstMatch, kind); shoot(mode + "_\(4 + i)" + kind)
            }
            element("parkio.plan.browseRow").tap(); shoot(mode + "_6added")
            app.navigationBars.buttons["Done"].firstMatch.tap(); sleep(1); shoot(mode + "_7day")
            tapWhenReady(element("parkio.myday.add"), "add"); sleep(1); app.swipeUp()
            app.swipeDown(); _ = app.buttons["Shopping"].firstMatch.waitForExistence(timeout: timeout)
            app.buttons["Shopping"].firstMatch.tap(); shoot(mode + "_8additem")
            app.swipeUp(); shoot(mode + "_9additem")
            app.terminate()
        }
    }
}
