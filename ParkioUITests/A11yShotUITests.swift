import XCTest

/// Only on the check branch: prints pictures and Apple's audit findings to the log.
final class A11yShotUITests: XCTestCase {
    private var app: XCUIApplication!
    private let env = ProcessInfo.processInfo.environment
    private var size: String { env["A11Y_SIZE"] ?? "L" }
    private var dark: Bool { env["A11Y_DARK"] == "1" }
    private var tag: String { (dark ? "dark" : "light") + "-" + size }
    private let myDayFile = "a11y-shots"

    override func setUp() { continueAfterFailure = true }

    private func launch(_ extra: [String] = [], size override: String? = nil) {
        app = XCUIApplication()
        app.launchArguments = ["-parkio-uitests", "-parkio-suppress-location", "-parkio-stub-showtimes", "-parkio-stub-ratings",
                               "-parkio-myday-file", myDayFile, "-hasSeenSmartExplanation", "YES",
                               "-com.disneytracker.appearanceMode", dark ? "dark" : "light",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + (override ?? size)]
        if !extra.contains("-com.disneytracker.lastActiveParkId") {
            app.launchArguments += ["-com.disneytracker.lastActiveParkId", "magic-kingdom"]
        }
        app.launchArguments += extra
        app.launch()
    }

    private func shoot(_ name: String, audit: Bool = true) {
        sleep(1)
        let image = XCUIScreen.main.screenshot().image
        let size = CGSize(width: 402, height: 402 * image.size.height / image.size.width)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1.25
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        let text = small.jpegData(compressionQuality: 0.5)!.base64EncodedString()
        var rest = Substring(text), n = 0
        while !rest.isEmpty { print("SHOT \(tag)_\(name) \(n) \(rest.prefix(4000))"); rest = rest.dropFirst(4000); n += 1 }
        guard audit, env["A11Y_AUDIT"] == "1" else { return }
        let types: XCUIAccessibilityAuditType = [.contrast, .hitRegion, .textClipped, .dynamicType]
        try? app.performAccessibilityAudit(for: types) { [tag] issue in
            let e = issue.element
            print("AUDIT \(tag)_\(name) | \(issue.compactDescription) | \(e?.label.prefix(60) ?? "-") | \(e?.identifier ?? "") | \(e.map { "\($0.frame.integral)" } ?? "")")
            return true
        }
    }

    private func el(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    @discardableResult private func tap(_ e: XCUIElement, _ what: String) -> Bool {
        guard e.waitForExistence(timeout: 15) else { print("MISSING \(tag) \(what)"); return false }
        for _ in 0..<12 where !e.isHittable { drag(0.75, 0.45) }
        e.tap(); return true
    }
    private func drag(_ from: Double, _ to: Double) {
        let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: from))
        a.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: to)),
                withVelocity: .fast, thenHoldForDuration: 0.2)
    }

    func test1Arts() {
        launch(["-parkio-select-epcot"]); sleep(5)
        let card = el("parkio.festival.homeCard")
        for _ in 0..<8 where !(card.exists && card.isHittable) { drag(0.7, 0.4) }
        shoot("home", audit: false)
        tap(card, "festival card"); sleep(3)
        for p in 1...(size == "L" ? 5 : 4) { shoot("list\(p)", audit: false); drag(0.82, 0.2) }
        let search = app.textFields["parkio.festival.search"]
        for (word, name) in [("Norway", "norway"), ("Colorful", "none"), ("Joffrey", "joffreys"), ("Deco", "deco")] where name != "none" {
            app.terminate(); app.launch(); sleep(3)
            tap(card, "card"); sleep(2)
            for _ in 0..<12 where !(search.exists && search.isHittable) { drag(0.7, 0.4) }
            search.tap(); search.typeText(word + "\n"); sleep(1); drag(0.7, 0.35)
            shoot("search-\(name)", audit: false)
            if name == "norway" {
                tap(el("parkio.festival.item"), "item"); sleep(4); shoot("item", audit: false)
                if (el("parkio.festival.item.wished").value as? String) != "on" { tap(el("parkio.festival.item.wished"), "wish") }
                app.navigationBars.buttons.firstMatch.tap(); sleep(1)
                tap(el("parkio.festival.wishListButton"), "wish list"); sleep(2); shoot("wishlist", audit: false)
            }
        }
    }
}
