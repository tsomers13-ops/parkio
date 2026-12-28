import XCTest

/// Only on this branch: prints small screenshots to the log so the new rows can be looked at.
final class ShotsUITests: XCTestCase {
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

    private func add(_ kind: String, _ name: String, button: String) {
        tap(el(button))
        if kind != "Ride" { tap(app.buttons[kind].firstMatch) }
        tap(el("parkio.myday.select"))
        tap(app.searchFields.firstMatch)
        app.searchFields.firstMatch.typeText(name)
        tap(el("parkio.plan.choice"))
        if name == "Matterhorn" { shoot("5-addsheet") }
        tap(app.navigationBars.buttons["Add"].firstMatch)
    }

    func testShots() {
        app = XCUIApplication()
        app.launchArguments += ["-parkio-uitests", "-parkio-suppress-location", "-parkio-stub-showtimes",
                                "-com.disneytracker.lastActiveParkId", "disneyland", "-hasSeenSmartExplanation", "YES"]
        app.launch()
        app.tabBars.buttons["My Day"].tap()
        add("Ride", "Space Mountain", button: "parkio.myday.add")
        add("Ride", "Matterhorn", button: "parkio.myday.add")
        add("Food & Drink", "Carnation", button: "parkio.myday.add")
        shoot("1-today")
        app.buttons["Log Space Mountain"].firstMatch.tap()
        shoot("2-logged")
        app.swipeDown()
        tap(el("parkio.plan.addDay"))
        shoot("6-datesheet")
        tap(el("parkio.plan.saveDate"))
        tap(el("parkio.plan.browse"))
        let row = app.descendants(matching: .any).matching(identifier: "parkio.plan.browseRow").firstMatch
        tap(row)
        shoot("3-browse")
        tap(app.navigationBars.buttons["Done"].firstMatch)
        shoot("4-planned")
    }
}
