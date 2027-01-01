import XCTest

/// "Share the star ratings you've already saved?", asked once. The app gets two sample stars
/// and an in-memory server (`-parkio-stub-ratings`), so nothing here reaches parkio.info.
final class OldStarsUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 20
    /// Where this test's answer is kept, so the app can be opened again.
    private let answerFile = "old-stars-\(UUID().uuidString)"

    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-parkio-uitests", "-parkio-suppress-location", "-parkio-stub-showtimes",
                               "-parkio-stub-ratings", "-hasSeenSmartExplanation", "YES",
                               "-parkio-old-stars", answerFile] + extra
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func waitForQuestion() {
        XCTAssertTrue(element("parkio.oldStars.title").waitForExistence(timeout: timeout), "the question didn't come")
    }

    private func waitUntilGone() {
        wait(for: [expectation(for: NSPredicate(format: "exists == false"),
                               evaluatedWith: element("parkio.oldStars.title"))], timeout: timeout)
    }

    private func assertNotAsked(_ why: String) {
        XCTAssertTrue(app.tabBars.buttons["My Day"].waitForExistence(timeout: timeout))
        XCTAssertFalse(element("parkio.oldStars.title").waitForExistence(timeout: 8), why)
    }

    /// The guest's own public rating of the sample restaurant.
    private func publicRating() -> String? {
        let venue = app.staticTexts["Akershus Royal Banquet Hall"].firstMatch
        XCTAssertTrue(venue.waitForExistence(timeout: timeout))
        venue.tap()
        let mine = element("parkio.rating.mine")
        XCTAssertTrue(mine.waitForExistence(timeout: timeout))
        wait(for: [expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: mine)], timeout: timeout)
        return mine.value as? String
    }

    func testAYesSharesTheStarsAndItIsNotAskedAgain() {
        launch(["-parkio-open-epcot-dining"])
        waitForQuestion()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'You have 2 star ratings'"))
            .firstMatch.exists, "the number of stars is wrong")
        element("parkio.oldStars.share").tap()
        waitUntilGone()
        sleep(2)
        XCTAssertEqual(publicRating(), "4.5 out of 5")
        app.terminate()
        launch()
        assertNotAsked("asked again after a yes")
    }

    func testANoSharesNothingAndItIsNotAskedAgain() {
        launch(["-parkio-open-epcot-dining"])
        waitForQuestion()
        element("parkio.oldStars.keep").tap()
        waitUntilGone()
        sleep(2)
        XCTAssertEqual(publicRating(), "not rated")
        app.terminate()
        launch()
        assertNotAsked("asked again after a no")
    }

    func testSwipingItAwayIsANo() {
        launch(["-parkio-open-epcot-dining"])
        waitForQuestion()
        let title = element("parkio.oldStars.title").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        title.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)),
                    withVelocity: .fast, thenHoldForDuration: 0)
        waitUntilGone()
        sleep(2)
        XCTAssertEqual(publicRating(), "not rated")
        app.terminate()
        launch()
        assertNotAsked("asked again after it was closed")
    }

    func testQuittingWithTheQuestionUpIsANo() {
        launch()
        waitForQuestion()
        app.terminate()
        launch(["-parkio-open-epcot-dining"])
        assertNotAsked("asked again after the app was closed")
        XCTAssertEqual(publicRating(), "not rated")
    }

    func testAGuestWithNoOldStarsIsNotAsked() {
        launch(["-parkio-no-old-stars"])
        assertNotAsked("asked about no stars")
    }

    /// A sheet that is already open stays, and the question comes after it.
    func testItWaitsForAnOpenSheet() {
        launch(["-parkio-open-log-park-day"])
        let sheet = app.navigationBars["Log Park Day"]
        XCTAssertTrue(sheet.waitForExistence(timeout: timeout), "Log Park Day is not open")
        XCTAssertFalse(element("parkio.oldStars.title").waitForExistence(timeout: 6), "the question came over another sheet")
        sheet.buttons["Cancel"].firstMatch.tap()
        waitForQuestion()
    }

    func testBothAnswersCanBeReachedAtTheLargestTextInDarkMode() {
        launch(["-com.disneytracker.appearanceMode", "dark",
                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        waitForQuestion()
        let screen = app.windows.firstMatch.frame
        for id in ["title", "share", "keep"] {
            let part = element("parkio.oldStars.\(id)")
            for _ in 0..<12 where !part.isHittable { app.swipeUp() }
            XCTAssertTrue(part.isHittable, "\(id) can't be reached")
            XCTAssertGreaterThanOrEqual(part.frame.minX, screen.minX)
            XCTAssertLessThanOrEqual(part.frame.maxX, screen.maxX)
        }
        element("parkio.oldStars.keep").tap()
        waitUntilGone()
    }
}
