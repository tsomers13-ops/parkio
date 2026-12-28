import XCTest

/// One-off check, only on this branch: festival notes written by 1.0.9 (36), read by this build.
final class UpgradeCheckUITests: XCTestCase {
    func testOldFestivalNotesAreInPastFestivals() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-parkio-uitests", "-parkio-suppress-location"]
        for _ in 0..<2 {
            app.launch()
            app.tabBars.buttons["Profile"].tap()
            let past = app.descendants(matching: .any)["parkio.profile.pastFestivals"].firstMatch
            for _ in 0..<4 where !past.exists { app.swipeUp() }
            XCTAssertTrue(past.waitForExistence(timeout: 20), "no Past festivals row after the update")
            past.tap()
            for (name, extra) in [("Prototype Cookie", "note: Upgrade note"), ("Ginger-Molasses Cookie", "1 photo"),
                                  ("Jelly Doughnut Milkshake", "favorite")] {
                let row = app.descendants(matching: .any).matching(NSPredicate(
                    format: "identifier == 'parkio.pastFestivals.item' AND label CONTAINS %@ AND label CONTAINS %@", name, extra)).firstMatch
                XCTAssertTrue(row.waitForExistence(timeout: 20), "\(name) (\(extra)) was lost in the update")
            }
            print("UPGRADE all three are there")
            app.terminate()
        }
    }
}
