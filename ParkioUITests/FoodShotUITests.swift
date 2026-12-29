import XCTest

/// Only on this branch: prints small screenshots to the log so the new rows can be looked at.
final class FoodShotUITests: XCTestCase {
    private var app: XCUIApplication!

    private func shoot(_ name: String) {
        sleep(2)
        let image = XCUIScreen.main.screenshot().image
        let size = CGSize(width: 402, height: 402 * image.size.height / image.size.width)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1.5
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        let text = small.jpegData(compressionQuality: 0.6)!.base64EncodedString()
        var rest = Substring(text), n = 0
        while !rest.isEmpty { print("SHOT \(name) \(n) \(rest.prefix(4000))"); rest = rest.dropFirst(4000); n += 1 }
    }

    private func el(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func tap(_ e: XCUIElement) { _ = e.waitForExistence(timeout: 20); e.tap() }

    func testShipToShore() {
        app = XCUIApplication()
        app.launchArguments += ["-parkio-uitests", "-parkio-suppress-location", "-parkio-stub-showtimes",
                                "-com.disneytracker.lastActiveParkId", "disneyland", "-hasSeenSmartExplanation", "YES"]
        app.launch()
        app.tabBars.buttons["My Day"].tap()
        tap(el("parkio.plan.addDay")); tap(el("parkio.plan.saveDate")); tap(el("parkio.plan.browse"))
        tap(app.segmentedControls.buttons["Food"].firstMatch)
        tap(app.searchFields.firstMatch)
        app.searchFields.firstMatch.typeText("Ship to Shore")
        let row = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == 'parkio.plan.browseRow' AND label == 'Ship to Shore Marketplace'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        row.tap()
        shoot("food")
    }
}
