import XCTest

/// An alarm on a My Day item, from Add Item and from the row. Alarms go to a stand-in, so
/// nothing rings and no permission question shows up.
final class MyDayAlarmUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 20

    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-parkio-uitests", "-parkio-suppress-location", "-parkio-stub-showtimes",
                               "-hasSeenSmartExplanation", "YES",
                               "-com.disneytracker.lastActiveParkId", "disneyland"] + extra
        app.launch()
        app.tabBars.buttons["My Day"].tap()
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tapWhenReady(_ element: XCUIElement, _ what: String,
                              file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "\(what) is missing", file: file, line: line)
        for _ in 0..<6 where !element.isHittable { app.swipeUp() }
        element.tap()
    }

    private func choose(_ option: String) {
        tapWhenReady(element("parkio.myday.alarm"), "the alarm choice")
        tapWhenReady(app.buttons[option].firstMatch, option)
    }

    private func expectLabel(_ text: String, on element: XCUIElement) {
        wait(for: [expectation(for: NSPredicate(format: "label CONTAINS %@", text), evaluatedWith: element)],
             timeout: timeout)
    }

    /// A custom item called Lunch, with the time the sheet suggests and an alarm at that time.
    private func addLunchWithAlarm() {
        tapWhenReady(element("parkio.myday.add"), "the add button")
        tapWhenReady(app.buttons["Custom"].firstMatch, "the Custom type")
        let name = app.textFields["What do you want to do?"]
        tapWhenReady(name, "the name")
        name.typeText("Lunch\n")
        let setTime = app.switches["Set a time"].firstMatch
        for _ in 0..<6 where !(setTime.exists && setTime.isHittable) { app.swipeUp() }
        setTime.switches.firstMatch.tap()
        choose("At the time")
    }

    func testAnAlarmSetWhileAddingShowsOnTheRowAndCanBeTakenOff() {
        launch()
        addLunchWithAlarm()
        expectLabel("Rings at", on: element("parkio.myday.alarmNote"))
        app.navigationBars.buttons["Add"].firstMatch.tap()

        let row = element("parkio.myday.rowAlarm")
        XCTAssertTrue(row.waitForExistence(timeout: timeout), "no alarm button on the row")
        expectLabel("Alarm for Lunch at", on: row)

        row.tap()
        choose("None")
        app.navigationBars.buttons["Save"].firstMatch.tap()
        expectLabel("Set an alarm for Lunch", on: row)
    }

    func testWhenAlarmsAreRefusedTheSheetAndTheRowSaySo() {
        launch(["-parkio-refuse-alarms"])
        addLunchWithAlarm()
        expectLabel("turned off for Parkio", on: element("parkio.myday.alarmNote"))
        XCTAssertTrue(app.buttons["Open Settings"].exists)
        app.navigationBars.buttons["Add"].firstMatch.tap()
        let row = element("parkio.myday.rowAlarm")
        XCTAssertTrue(row.waitForExistence(timeout: timeout), "no alarm button on the row")
        expectLabel("is off", on: row)
    }
}
