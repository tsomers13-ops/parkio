// MapSearchUITests.swift — the map's Find chip: search a place by name, pick
// it, and the map selects it.

import XCTest

final class MapSearchUITests: XCTestCase {

    private var app: XCUIApplication!
    private let timeout: TimeInterval = 30

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        // Deterministic entry: Map tab, EPCOT selected.
        app.launchArguments += ["-parkio-uitests", "-parkio-open-epcot-map"]
        app.launch()
    }

    override func tearDown() {
        app = nil
        super.tearDown()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func anyRouteState() -> XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier IN %@", [
                "walking-route-unavailable",
                "walking-route-available",
                "walking-route-loading",
            ])
        ).firstMatch
    }

    /// Typing must not stall or drop letters: the field holds the whole word.
    func testFindFieldTakesWholeWordWhileTyping() {
        let find = element("parkio.map.findChip")
        XCTAssertTrue(find.waitForExistence(timeout: timeout), "The Find chip is missing from the map")
        find.tap()

        let field = app.textFields["parkio.map.findField"]
        XCTAssertTrue(field.waitForExistence(timeout: timeout), "The Find sheet has no search field")
        field.tap()

        let started = Date()
        field.typeText("starbucks")
        let elapsed = Date().timeIntervalSince(started)

        XCTAssertEqual(field.value as? String, "starbucks", "The Find field lost letters while typing")
        XCTAssertLessThan(elapsed, 10, "Typing 9 letters into the Find field took \(elapsed)s")
    }

    /// Same typing check with live data: no -parkio-uitests, so wait times,
    /// weather and showtimes load as in a normal run. The sheet sits open for
    /// 15 s first, so a live refresh lands while it is showing.
    func testFindFieldTakesWholeWordWithLiveData() {
        let live = XCUIApplication()
        live.launch()

        let mapTab = live.tabBars.buttons["Map"]
        XCTAssertTrue(mapTab.waitForExistence(timeout: timeout), "No Map tab\n\(live.debugDescription)")
        mapTab.tap()

        // No launch shortcut without -parkio-uitests, so pick EPCOT with its pill.
        let epcot = live.buttons["EPCOT"].firstMatch
        XCTAssertTrue(epcot.waitForExistence(timeout: timeout), "No EPCOT pill\n\(live.debugDescription)")
        epcot.tap()

        let find = live.descendants(matching: .any).matching(identifier: "parkio.map.findChip").firstMatch
        XCTAssertTrue(find.waitForExistence(timeout: timeout), "No Find chip\n\(live.debugDescription)")
        find.tap()

        let field = live.textFields["parkio.map.findField"]
        XCTAssertTrue(field.waitForExistence(timeout: timeout), "No Find field")
        Thread.sleep(forTimeInterval: 15)
        field.tap()

        let started = Date()
        field.typeText("starbucks")
        let elapsed = Date().timeIntervalSince(started)
        print("FIND-TYPING-ELAPSED: \(elapsed)s, field=\(String(describing: field.value))")

        XCTAssertEqual(field.value as? String, "starbucks", "The Find field lost letters while typing")
        XCTAssertLessThan(elapsed, 10, "Typing 9 letters took \(elapsed)s")
    }

    func testFindChipSearchesByNameAndSelectsThePlace() {
        let find = element("parkio.map.findChip")
        XCTAssertTrue(find.waitForExistence(timeout: timeout), "The Find chip is missing from the map")
        find.tap()

        let field = app.textFields["parkio.map.findField"]
        XCTAssertTrue(field.waitForExistence(timeout: timeout), "The Find sheet has no search field")
        field.tap()
        field.typeText("figment")

        let result = element("parkio.map.findResult.Journey Into Imagination With Figment")
        XCTAssertTrue(result.waitForExistence(timeout: timeout), "Searching 'figment' did not list the ride")
        result.tap()

        let sheetGone = expectation(
            for: NSPredicate(format: "exists == false"),
            evaluatedWith: element("parkio.map.findSheet")
        )
        wait(for: [sheetGone], timeout: timeout)
        // A walking-route state only shows for a selected place.
        XCTAssertTrue(anyRouteState().waitForExistence(timeout: timeout),
                      "Picking a search result did not select the place on the map")
    }
}
