import XCTest

/// Only on the check branch: pictures, and a real alarm in the simulator.
final class AlarmShotUITests: XCTestCase {
    private var app: XCUIApplication!
    private let env = ProcessInfo.processInfo.environment
    private var size: String { env["A11Y_SIZE"] ?? "L" }
    private var dark: Bool { env["A11Y_DARK"] == "1" }
    private var tag: String { (dark ? "dark" : "light") + "-" + size }
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    override func setUp() { continueAfterFailure = true }

    private func launch(_ extra: [String]) {
        app = XCUIApplication()
        app.launchArguments = ["-parkio-uitests", "-parkio-suppress-location", "-parkio-stub-showtimes",
            "-hasSeenSmartExplanation", "YES", "-com.disneytracker.appearanceMode", dark ? "dark" : "light",
            "-com.disneytracker.lastActiveParkId", "disneyland",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + size] + extra
        app.launch()
        app.tabBars.buttons["My Day"].tap()
    }
    private func shoot(_ name: String) {
        sleep(1)
        let image = XCUIScreen.main.screenshot().image
        let size = CGSize(width: 402, height: 402 * image.size.height / image.size.width)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1.5
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        var rest = Substring(small.jpegData(compressionQuality: 0.5)!.base64EncodedString()), n = 0
        while !rest.isEmpty { print("SHOT \(tag)_\(name) \(n) \(rest.prefix(4000))"); rest = rest.dropFirst(4000); n += 1 }
    }
    private func el(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func tap(_ e: XCUIElement, _ what: String) {
        guard e.waitForExistence(timeout: 15) else { print("MISSING \(tag) \(what)"); shoot("missing-\(what)"); return }
        for _ in 0..<12 where !e.isHittable { app.swipeUp() }
        e.tap()
    }
    private func add(_ name: String) {
        if el("parkio.myday.add").exists { tap(el("parkio.myday.add"), "add") }
        tap(app.buttons["Custom"].firstMatch, "custom")
        let f = app.textFields["What do you want to do?"]; tap(f, "name"); f.typeText(name + "\n")
    }
    private func choose(_ o: String) { tap(el("parkio.myday.alarm"), "alarm"); sleep(1); shoot("menu"); tap(app.buttons[o].firstMatch, "option") }

    func test1Screens() {
        launch([])
        add("Lunch at Carnation Café")
        let s = app.switches["Set a time"].firstMatch
        for _ in 0..<12 where !(s.exists && s.isHittable) { app.swipeUp() }
        s.switches.firstMatch.tap(); sleep(1); app.swipeUp(); shoot("add-none")
        choose("5 minutes before"); shoot("add-set")
        app.navigationBars.buttons["Add"].firstMatch.tap(); sleep(2); shoot("row")
        tap(el("parkio.myday.rowAlarm"), "rowalarm"); sleep(1); shoot("sheet"); app.swipeUp(); shoot("sheet-scrolled")
        app.navigationBars.buttons["Cancel"].firstMatch.tap(); sleep(1)
        // A ride today has the most buttons on its row.
        tap(el("parkio.myday.add"), "add"); tap(el("parkio.myday.select"), "select")
        tap(app.descendants(matching: .any).matching(identifier: "parkio.plan.choice").firstMatch, "ride")
        sleep(1)
        let s2 = app.switches["Set a time"].firstMatch
        for _ in 0..<12 where !(s2.exists && s2.isHittable) { app.swipeUp() }
        s2.switches.firstMatch.tap(); choose("At the time")
        app.navigationBars.buttons["Add"].firstMatch.tap(); sleep(2); shoot("ride-row"); app.swipeUp(); shoot("ride-row2")
    }

    private func ring(_ kind: String, _ extra: [String], lock: Bool) {
        let file = "ring-\(UUID().uuidString)"
        launch(["-parkio-real-alarms", "-parkio-myday-file", file] + extra)
        add("Lunch")
        app.navigationBars.buttons["Add"].firstMatch.tap(); sleep(1)
        let row = app.staticTexts["Lunch"].firstMatch
        _ = row.waitForExistence(timeout: 10); row.press(forDuration: 1.5); tap(app.buttons["Set Time"].firstMatch, "settime"); sleep(1)
        let due = Date().addingTimeInterval(100)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX")
        for (i, p) in ["h", "mm", "a"].enumerated() { f.dateFormat = p
            app.pickerWheels.element(boundBy: i).adjust(toPickerWheelValue: f.string(from: due)) }
        choose("At the time"); sleep(3); shoot("\(kind)-question")
        for s in springboard.alerts.buttons.allElementsBoundByIndex { print("MISSING note: question button \(s.label)") }
        let allow = springboard.buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 5) { allow.tap() } else { print("MISSING \(kind) Allow") }
        sleep(2); shoot("\(kind)-allowed")
        app.navigationBars.buttons["Save"].firstMatch.tap(); sleep(2); shoot("\(kind)-row")
        print("MISSING note: \(kind) row says \(el("parkio.myday.rowAlarm").label), due \(due), now \(Date())")
        if lock { XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton")) } else { XCUIDevice.shared.press(.home) }
        let cal = Calendar.current
        let at = cal.date(from: cal.dateComponents([.year, .month, .day, .hour, .minute], from: due))!
        sleep(UInt32(max(1, at.timeIntervalSinceNow + 2))); shoot("\(kind)-ringing")
        print("MISSING note: \(kind) springboard buttons: " + springboard.buttons.allElementsBoundByIndex.prefix(12).map(\.label).joined(separator: " | "))
        sleep(5); shoot("\(kind)-ringing2")
        // Opening Parkio while it rings leaves it ringing; then stop it.
        app.activate(); sleep(3); shoot("\(kind)-opened-while-ringing")
    }
    func test2RingUnlocked() { ring("alarm", [], lock: false) }
    func test3RingLocked() { ring("locked", [], lock: true) }
    func test4Notification() { ring("notif", ["-parkio-notification-alarms"], lock: false) }
}
