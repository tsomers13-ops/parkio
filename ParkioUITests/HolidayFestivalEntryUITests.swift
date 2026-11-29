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

    func testDiningListKeepsASmallerLinkToTheFestival() {
        app.launchArguments += ["-parkio-uitests", "-parkio-open-epcot-dining", "-parkio-suppress-location"]
        app.launch()

        let link = element("parkio.festival.holidays.entry")
        XCTAssertTrue(link.waitForExistence(timeout: timeout), "Festival link missing on the dining list")
        link.tap()
        XCTAssertTrue(element("parkio.festival.holidays.entertainment").waitForExistence(timeout: timeout))
    }
}
