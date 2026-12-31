import XCTest

/// Whole screens at the largest accessibility text size: nothing hangs off the edge.
/// And the small close buttons on Home, which take a tap 44 points wide.
final class LargeTextUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 20

    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String] = [], largeText: Bool = true) {
        app = XCUIApplication()
        app.launchArguments = ["-parkio-uitests", "-parkio-suppress-location", "-parkio-stub-showtimes",
                               "-parkio-stub-ratings", "-hasSeenSmartExplanation", "YES"] + extra
        if largeText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName",
                                    "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func drag(up distance: Double = 0.4) {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.80))
        from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.80 - distance)),
                   withVelocity: .fast, thenHoldForDuration: 0.2)
    }

    private func scroll(to element: XCUIElement, _ what: String) {
        _ = element.waitForExistence(timeout: timeout)
        for _ in 0..<25 where !(element.exists && element.isHittable) { drag() }
        XCTAssertTrue(element.exists && element.isHittable, "\(what) is missing")
    }

    /// The first of these that can be tapped where the page is, scrolling on until there is one.
    private func firstHittable(_ query: XCUIElementQuery, scroll: () -> Void) -> XCUIElement? {
        _ = query.firstMatch.waitForExistence(timeout: 5)
        for _ in 0..<30 {
            if query.firstMatch.exists, let hit = query.allElementsBoundByIndex.first(where: \.isHittable) { return hit }
            scroll()
        }
        return nil
    }

    /// Fully between the left and right edges, and not one letter to a line.
    private func assertOnScreen(_ element: XCUIElement, _ what: String,
                                file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(what) is missing", file: file, line: line)
        let frame = element.frame, screen = app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(frame.minX, screen.minX - 1, "\(what) is cut off on the left", file: file, line: line)
        XCTAssertLessThanOrEqual(frame.maxX, screen.maxX + 1, "\(what) is cut off on the right", file: file, line: line)
    }

    private func tapPark(_ name: String) {
        // A menu entry is a button or a menu item depending on the iOS version, and the
        // picker's own label also contains the park's name, so leave the picker out.
        let choice = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND identifier != %@", name, "parkio.plan.parkPicker"))
            .matching(NSPredicate(format: "elementType == %d OR elementType == %d",
                                  XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.menuItem.rawValue))
            .firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: timeout), "\(name) is not in the park menu")
        choice.tap()
    }

    func testTheFestivalItemPageFitsTheScreen() throws {
        launch(["-parkio-sample-festival", "-parkio-select-epcot"])
        scroll(to: element("parkio.festival.homeCard"), "the festival card")
        element("parkio.festival.homeCard").tap()
        XCTAssertTrue(element("parkio.festival.entertainment").waitForExistence(timeout: timeout))
        // The first booths are far down at this size: fast swipes, then any row on screen.
        let rows = app.descendants(matching: .any).matching(identifier: "parkio.festival.item")
        try XCTUnwrap(firstHittable(rows) { app.swipeUp(velocity: .fast) }, "no festival item on screen").tap()
        XCTAssertTrue(element("parkio.festival.item.screen").waitForExistence(timeout: timeout))
        // The page's own title block, then the controls further down.
        for id in ["wished", "tasted", "favorite"] {
            let toggle = element("parkio.festival.item.\(id)")
            scroll(to: toggle, id)
            assertOnScreen(toggle, "the \(id) button")
            XCTAssertGreaterThan(toggle.frame.width, 200, "the \(id) button is squeezed")
        }
    }

    func testMyDayFitsTheScreen() {
        launch(["-parkio-myday-file", "large-text-\(UUID().uuidString)"])
        app.tabBars.buttons["My Day"].tap()
        assertOnScreen(element("parkio.plan.addDay"), "Plan a day")
        let title = app.staticTexts["Build your day"]
        scroll(to: title, "the empty state")
        assertOnScreen(title, "the empty state")
        let add = app.buttons["Add Your First Item"]
        scroll(to: add, "Add Your First Item")
        assertOnScreen(add, "Add Your First Item")

        // A planned day is a list, and the day buttons are its first row.
        let addDay = element("parkio.plan.addDay")
        for _ in 0..<5 where !(addDay.exists && addDay.isHittable) { app.swipeDown() }
        addDay.tap()
        let save = element("parkio.plan.saveDate")
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        // The park is written out, not "Magi…gdom", and can be changed.
        let park = element("parkio.plan.parkPicker")
        assertOnScreen(park, "the park")
        // The sheet starts on the park that is selected elsewhere, so pick one it isn't on.
        let target = park.label.contains("EPCOT") ? "Magic Kingdom" : "EPCOT"
        let start = target == "EPCOT" ? "Magic Kingdom" : "EPCOT"
        // The menu opens from the top of the row, beside "Park", as well as from its bottom.
        XCTAssertGreaterThan(park.frame.height, 130, "the row's margins and its title aren't part of the button")
        for (height, name) in [(0.08, target), (0.92, start), (0.5, target)] {
            park.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: height)).tap()
            tapPark(name)
            let changed = expectation(for: NSPredicate(format: "label CONTAINS %@", name), evaluatedWith: park)
            wait(for: [changed], timeout: timeout)
        }
        save.tap()
        XCTAssertTrue(element("parkio.plan.title").waitForExistence(timeout: timeout))
        // "Wednesday, December 30" needs two lines, about 65 points each: one line is cut off.
        let date = element("parkio.plan.title")
        scroll(to: date, "the planned day's date")
        XCTAssertGreaterThan(date.frame.height, 100, "the date is cut off after one line")
        for _ in 0..<3 where !addDay.isHittable { app.swipeDown() }
        assertOnScreen(addDay, "Plan a day, above a planned day")
        XCTAssertGreaterThan(addDay.frame.width, 200, "Plan a day has lost its words")
        XCTAssertLessThan(addDay.frame.height, 130, "Plan a day is squeezed")

        // The days are one button with a menu at this size, and it leads back to today.
        let days = element("parkio.plan.dayMenu")
        assertOnScreen(days, "the day button")
        days.tap()
        let today = app.buttons["Today"].firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: timeout), "the day menu has no Today")
        today.tap()
        scroll(to: title, "today's empty state")
    }

    func testTheRideListFitsTheScreenAndItsAddButtonWorks() throws {
        launch(["-com.disneytracker.lastActiveParkId", "magic-kingdom"])
        scroll(to: app.buttons["See All"].firstMatch, "See All")
        app.buttons["See All"].firstMatch.tap()
        let row = element("parkio.attraction.row")
        scroll(to: row, "a ride")
        assertOnScreen(row, "the ride's row")
        // Any ride's button: the first one may have scrolled off the top by the time one shows.
        let adds = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH 'parkio.attraction.addToMyDay.'"))
        let add = try XCTUnwrap(firstHittable(adds) { drag(up: 0.25) }, "no add button on screen")
        assertOnScreen(add, "the add button")
        add.tap()
        XCTAssertTrue(app.buttons["Add to Today"].firstMatch.waitForExistence(timeout: timeout))
    }

    /// The close button on the welcome banner is a 10 point cross. A tap 18 points away from
    /// its middle still closes it.
    func testTheWelcomeBannerClosesFromBesideTheCross() throws {
        launch(largeText: false)
        let close = element("parkio.home.welcome.dismiss")
        // The banner is for someone who has logged nothing and never closed it.
        guard close.waitForExistence(timeout: timeout) else {
            throw XCTSkip("the welcome banner was closed, or a ride logged, on this simulator before")
        }
        scroll(to: close, "the welcome banner's close button")
        // Home grows while its live sections load.
        var last = CGRect.null
        for _ in 0..<10 where close.frame != last { last = close.frame; sleep(1) }
        close.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: -18, dy: 0)).tap()
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: close)
        wait(for: [gone], timeout: timeout)
    }
}
