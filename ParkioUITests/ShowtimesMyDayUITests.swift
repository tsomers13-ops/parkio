import XCTest

/// "Showtimes today" → add a show to My Day. A fixed list stands in for the live API
/// (`-parkio-stub-showtimes`): "Luminous The Symphony of Us" at +5, +65 and +125 minutes.
final class ShowtimesMyDayUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 20

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location",
                                "-parkio-stub-showtimes"]
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testAddingAShowFromShowtimesTodayPutsItInTheRightMyDaySection() throws {
        // The stub's later times must still fall on today's date in Orlando.
        var orlando = Calendar(identifier: .gregorian)
        orlando.timeZone = TimeZone(identifier: "America/New_York")!
        let inTwoHours = Date().addingTimeInterval(130 * 60)
        try XCTSkipUnless(orlando.isDate(Date(), inSameDayAs: inTwoHours), "too close to midnight in Orlando")

        app.launch()

        let card = element("parkio.showtimes.today")
        for _ in 0..<12 where !card.exists { app.swipeUp() }
        XCTAssertTrue(card.waitForExistence(timeout: timeout), "Showtimes today did not appear")

        let add = card.descendants(matching: .any).matching(identifier: "parkio.showtimes.addToMyDay").firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: timeout))
        XCTAssertEqual(add.label, "Add Luminous The Symphony of Us to My Day")
        while !add.isHittable { app.swipeUp() }
        let firstTimeDate = Date().addingTimeInterval(5 * 60)
        add.tap()

        let times = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]{1,2}:[0-9]{2} (AM|PM)$"))
        XCTAssertTrue(times.firstMatch.waitForExistence(timeout: 5), "the showtime menu did not open")
        XCTAssertEqual(times.count, 3, "one entry per remaining time")
        times.element(boundBy: 0).tap()
        waitForMenuToClose(times)

        // Opening the menu again shows the first time checked; tapping it removes it, and it can be re-added.
        let marked = app.buttons.matching(NSPredicate(format: "label CONTAINS 'on My Day'"))
        openMenu(add, until: marked.firstMatch)
        marked.firstMatch.tap()                                   // remove…
        waitForMenuToClose(times)
        openMenu(add, until: times.firstMatch)
        XCTAssertEqual(marked.count, 0, "removing should clear the check mark")
        times.element(boundBy: 0).tap()                           // …and add again
        waitForMenuToClose(times)

        app.tabBars.buttons["My Day"].tap()
        let title = app.staticTexts["Luminous The Symphony of Us"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: timeout), "the show is not on My Day")
        XCTAssertEqual(app.staticTexts.matching(identifier: "Luminous The Symphony of Us").count, 1, "added once")

        // It sits under the section for its hour: header above it, no later header above it.
        let hour = Calendar.current.component(.hour, from: firstTimeDate)
        let section = hour < 12 ? "Morning" : (hour < 17 ? "Afternoon" : "Evening")
        let header = app.staticTexts[section].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: timeout), "no \(section) section")
        XCTAssertGreaterThan(title.frame.minY, header.frame.minY, "the show is above the \(section) header")
        for other in ["Morning", "Afternoon", "Evening", "Anytime"] where other != section {
            let h = app.staticTexts[other].firstMatch
            if h.exists && h.frame.minY > header.frame.minY {
                XCTAssertLessThan(title.frame.minY, h.frame.minY, "the show falls under \(other)")
            }
        }
    }

    /// Gives a closing menu a moment to finish. Not an assertion: the next step re-opens
    /// the menu with retries and checks what it shows.
    private func waitForMenuToClose(_ times: XCUIElementQuery) {
        let gone = NSPredicate(format: "exists == false")
        _ = XCTWaiter().wait(for: [expectation(for: gone, evaluatedWith: times.firstMatch)], timeout: 4)
    }

    /// Taps the add button until the wanted menu entry appears (a menu can swallow the first tap while closing).
    private func openMenu(_ add: XCUIElement, until entry: XCUIElement) {
        for _ in 0..<3 where !entry.exists {
            add.tap()
            _ = entry.waitForExistence(timeout: 4)
        }
        XCTAssertTrue(entry.exists, "the showtime menu did not show the expected entry")
    }
}
