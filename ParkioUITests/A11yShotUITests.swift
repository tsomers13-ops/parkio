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

    func test1Home() {
        launch(); sleep(12)
        for page in 1...(size == "L" ? 4 : 7) { shoot("home\(page)", audit: page < 5); drag(0.82, 0.18) }
        launch(["-parkio-sample-festival", "-parkio-select-epcot"]); sleep(6)
        shoot("epcothome")
    }

    func test2Lists() {
        launch(); sleep(4)
        if tap(app.buttons["See All"].firstMatch, "See All") {
            sleep(4); shoot("seeall1"); drag(0.8, 0.3); shoot("seeall2", audit: false)
            if tap(el("parkio.attraction.row"), "ride row") {
                sleep(4); shoot("ride1"); drag(0.8, 0.3); shoot("ride2"); drag(0.8, 0.3); shoot("ride3", audit: false)
            }
        }
        launch(["-parkio-open-epcot-dining"]); sleep(5)
        shoot("food1"); drag(0.8, 0.3); shoot("food2", audit: false)
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'parkio.dining.venueRow.'")).firstMatch
        if tap(row, "venue row") {
            sleep(4); for p in 1...2 { shoot("restaurant\(p)", audit: p < 3); drag(0.8, 0.25) }
            for _ in 0..<6 where !(el("parkio.rating.details").exists && el("parkio.rating.details").isHittable) { drag(0.4, 0.7) }
            if tap(el("parkio.rating.details"), "rate") { sleep(2); shoot("rateform", audit: false) }
        }
    }

    func test3MyDay() {
        launch(size: "L"); app.tabBars.buttons["My Day"].tap()
        for (kind, name) in [("ride", "Space Mountain"), ("ride", "Seven Dwarfs Mine Train")] {
            _ = kind
            tap(el("parkio.myday.add"), "add"); tap(el("parkio.myday.select"), "select")
            tap(app.searchFields.firstMatch, "search"); app.searchFields.firstMatch.typeText(name)
            tap(el("parkio.plan.choice"), name); tap(app.navigationBars.buttons["Add"].firstMatch, "Add"); sleep(1)
        }
        tap(el("parkio.myday.log"), "log")
        tap(el("parkio.plan.addDay"), "Plan a day"); sleep(2)
        let last = app.buttons.matching(NSPredicate(format: "label ENDSWITH ' 31'")).firstMatch
        if tap(last, "the 31st") { sleep(1); shoot("Ldayplan", audit: false) }
        tap(app.buttons.matching(NSPredicate(format: "label ENDSWITH ' 30'")).firstMatch, "the 30th")
        tap(el("parkio.plan.saveDate"), "Plan")
        for months in 1...2 {
            tap(el("parkio.plan.addDay"), "Plan a day"); for _ in 0..<months { tap(app.buttons["Next Month"].firstMatch, "Next Month") }
            tap(app.buttons.matching(NSPredicate(format: "label ENDSWITH ' 15'")).firstMatch, "the 15th")
            tap(el("parkio.plan.saveDate"), "Plan"); sleep(1)
        }
        shoot("chips3", audit: false)
        tap(el("parkio.plan.browse"), "browse"); sleep(2)
        tap(app.descendants(matching: .any).matching(identifier: "parkio.plan.browseRow").firstMatch, "browse row"); sleep(1)
        tap(app.navigationBars.buttons["Done"].firstMatch, "Done")
        launch(); sleep(5); app.tabBars.buttons["My Day"].tap()
        shoot("myday1"); drag(0.8, 0.35); shoot("myday2", audit: false)
        for _ in 0..<4 where !(el("parkio.plan.addDay").exists && el("parkio.plan.addDay").isHittable) { drag(0.4, 0.8) }
        tap(el("parkio.plan.addDay"), "Plan a day"); sleep(2); shoot("dayplan1", audit: false)
        drag(0.8, 0.4); shoot("dayplan2", audit: false)
        let later = app.buttons.matching(NSPredicate(format: "label ENDSWITH ' 31'")).firstMatch
        if tap(later, "the 31st") { sleep(1); shoot("dayplan3", audit: false) }
        tap(app.navigationBars.buttons["Cancel"].firstMatch, "Cancel"); sleep(1)
        let menu = el("parkio.plan.dayMenu")
        if menu.exists { menu.tap(); sleep(1); shoot("daymenu", audit: false) }
        let day = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH 'parkio.plan.day.2' OR (elementType == 9 AND label ENDSWITH ', MK' AND label CONTAINS ', ')")).firstMatch
        if tap(day, "planned day") { sleep(4); shoot("planned1"); drag(0.8, 0.35); shoot("planned2", audit: false) }
        tap(el("parkio.myday.add"), "add"); sleep(2); shoot("additem")
        app.terminate()
        launch(["-parkio-myday-file", "a11y-empty"])
        app.terminate(); app.launchArguments = app.launchArguments.map { $0 == myDayFile ? "a11y-empty" : $0 }; app.launch()
        app.tabBars.buttons["My Day"].tap(); shoot("mydayempty")
    }

    func test4Festival() {
        launch(["-parkio-sample-festival", "-parkio-select-epcot"], size: "L")
        tap(el("parkio.festival.homeCard"), "festival card")
        let search = app.textFields["parkio.festival.search"]
        for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
        search.tap(); search.typeText("Cheese Fondue\n")
        if tap(el("parkio.festival.item"), "item"), (el("parkio.festival.item.wished").value as? String) != "on" {
            el("parkio.festival.item.wished").tap()
        }
        launch(["-parkio-sample-festival", "-parkio-select-epcot"]); sleep(3)
        if tap(el("parkio.festival.homeCard"), "festival card") {
            sleep(3); for p in 1...3 { shoot("festival\(p)", audit: p < 3); drag(0.8, 0.2) }
            tap(el("parkio.festival.wishListButton"), "wish list"); sleep(2); shoot("wishlist")
            if tap(el("parkio.festival.wishlist.row"), "wish row") {
                sleep(3); shoot("festitem1"); drag(0.8, 0.25); shoot("festitem2"); drag(0.8, 0.25); shoot("festitem3", audit: false)
            }
        }
    }

    func test5MapAndProfile() {
        launch(["-parkio-open-map"]); app.tabBars.buttons["Map"].tap(); sleep(10); shoot("map")
        app.tabBars.buttons["Profile"].tap(); sleep(2)
        for p in 1...(size == "L" ? 2 : 4) { shoot("profile\(p)", audit: p < 3); drag(0.8, 0.2) }
    }

    func test6Build43() {
        launch(["-parkio-select-epcot"]); sleep(12)
        for page in 1...(size == "L" ? 1 : 4) { shoot("e\(page)", audit: false); drag(0.82, 0.18) }
        launch(["-parkio-open-epcot-dining"]); sleep(5); shoot("dining", audit: false)
        launch(["-parkio-open-epcot-attractions"]); sleep(5); shoot("attractions", audit: false)
        if size == "L" { tap(el("parkio.attractions.category.dining"), "Dining chip"); sleep(2); shoot("attrdining", audit: false) }
        launch(["-parkio-select-epcot"])
        app.terminate(); app.launchArguments = app.launchArguments.map { $0 == myDayFile ? "a11y-empty43" : $0 }; app.launch()
        app.tabBars.buttons["My Day"].tap(); sleep(2); shoot("empty1", audit: false); drag(0.75, 0.35); shoot("empty2", audit: false)
        for _ in 0..<4 where !(el("parkio.plan.addDay").exists && el("parkio.plan.addDay").isHittable) { drag(0.4, 0.8) }
        tap(el("parkio.plan.addDay"), "Plan a day"); sleep(2); shoot("plan", audit: false)
    }

    func test7Arts() {
        launch(["-parkio-select-epcot"], size: "L")
        tap(el("parkio.festival.homeCard"), "festival card")
        for (query, id) in [("Enchanted Rose", "rose"), ("Hazelnut Praline", "bolle")] {
            let search = app.textFields["parkio.festival.search"]
            for _ in 0..<15 where !(search.exists && search.isHittable) { app.swipeUp() }
            search.tap()
            if let old = search.value as? String, old != search.placeholderValue { search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count)) }
            search.typeText(query + "\n")
            if tap(el("parkio.festival.item"), id), (el("parkio.festival.item.wished").value as? String) != "on" {
                el("parkio.festival.item.wished").tap()
            }
            app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1)
        }
        launch(["-parkio-select-epcot"]); sleep(6)
        let pill = el("parkio.festival.homeWishLink")
        for _ in 0..<12 where !(pill.exists && pill.isHittable) { drag(0.7, 0.45) }
        shoot("pill", audit: false)
        if tap(pill, "pill") {
            sleep(2); shoot("wish1", audit: false); drag(0.8, 0.3); shoot("wish2", audit: false); drag(0.8, 0.3); shoot("wish3", audit: false)
            for _ in 0..<4 { drag(0.3, 0.8) }
            if tap(el("parkio.festival.wishlist.row"), "wish row") { sleep(2); for p in 1...3 { shoot("dish\(p)", audit: false); drag(0.8, 0.25) } }
        }
        launch(["-parkio-select-epcot"]); sleep(6)
        if tap(el("parkio.festival.homeCard"), "festival card") {
            sleep(3)
            let chip = el("parkio.festival.filter.trail")
            let note = el("parkio.festival.budget.note")
            for _ in 0..<12 where !(note.exists && note.isHittable) { drag(0.75, 0.45) }
            shoot("budget", audit: false)
            tap(chip, "trail chip"); sleep(1); shoot("trail", audit: false)
        }
    }
}
