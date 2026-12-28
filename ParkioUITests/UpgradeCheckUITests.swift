import XCTest

/// One-off check, only on this branch: My Day's list written by 1.0.9 (36), read by this build.
final class UpgradeCheckUITests: XCTestCase {
    func testTheOldListIsStillToday() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-parkio-uitests", "-parkio-suppress-location"]
        for _ in 0..<2 {
            app.launch()
            app.tabBars.buttons["My Day"].tap()
            for title in ["Upgrade Ride", "Upgrade Churro", "Upgrade Show"] {
                let row = app.staticTexts[title].firstMatch
                for _ in 0..<4 where !row.exists { app.swipeUp() }
                XCTAssertTrue(row.waitForExistence(timeout: 20), "\(title) was lost in the update")
            }
            app.terminate()
        }
    }
}
