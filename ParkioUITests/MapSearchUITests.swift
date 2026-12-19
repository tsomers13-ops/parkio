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

    func testFindChipSearchesByNameAndSelectsThePlace() {
        let find = element("parkio.map.findChip")
        XCTAssertTrue(find.waitForExistence(timeout: timeout), "The Find chip is missing from the map")
        find.tap()

        let field = app.searchFields.firstMatch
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
