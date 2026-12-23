// DemoWalkthroughUITests.swift — a paced, scripted tour of the app for a how-to
// video. It is not a regression test: it only runs when PARKIO_DEMO=1 is set
// (see Tools/demo-video/record-demo.sh), so it never slows the normal suite.
//
// Scenes (each also runs alone, with the earlier scenes replayed quickly first):
//   1 Home            tonight's Candlelight narrator card, a little scrolling
//   2 EPCOT map       live waits, a gentle pinch
//   3 Festival chip   zoom-to-fit, booth numbers and show letters, a count bubble
//   4 Booth menu      booth 17 sheet, scroll to Melon Breeze and the cookie mark
//   5 Tracker         Wished on the sheet, then Tasted, Favorite, a 5.0 rating, a note
//   6 Festival list   search "cookie", Cookie Stroll and Tasted filters
//   7 My Day          Candlelight showtime and a booth, then the My Day tab
//   8 Festival off    the map goes back to normal
//
// Pacing: about 2 s of stillness on each settled screen, 1 s before and after
// each tap, slow scrolls. Timestamps of each scene go to PARKIO_DEMO_MARKS so
// the full take can be cut into per-scene clips.

import XCTest

final class DemoWalkthroughUITests: XCTestCase {

    private var app: XCUIApplication!
    private var paced = true
    private let timeout: TimeInterval = 30

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["PARKIO_DEMO"] == "1",
                          "Demo recording only: set PARKIO_DEMO=1")
        var orlando = Calendar(identifier: .gregorian)
        orlando.timeZone = TimeZone(identifier: "America/New_York")!
        let firstHiddenDay = orlando.date(from: DateComponents(year: 2026, month: 12, day: 31))!
        try XCTSkipIf(Date() >= firstHiddenDay, "The Festival of the Holidays is over")
        continueAfterFailure = false

        // A location prompt would show on camera; the recording script grants
        // permission first, this is only a safety net.
        addUIInterruptionMonitor(withDescription: "Location permission") { alert in
            for label in ["Allow While Using App", "Allow Once", "Allow"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
        app = XCUIApplication()
        app.launchArguments += ["-parkio-uitests", "-parkio-select-epcot"]
    }

    // MARK: - Tests

    func testFullWalkthrough()  { run(through: 8, pacedFrom: 1) }
    func testScene01Home()      { run(through: 1, pacedFrom: 1) }
    func testScene02Map()       { run(through: 2, pacedFrom: 2) }
    func testScene03FestivalChip() { run(through: 3, pacedFrom: 3) }
    func testScene04BoothMenu() { run(through: 4, pacedFrom: 4) }
    func testScene05Tracker()   { run(through: 5, pacedFrom: 5) }
    func testScene06FestivalList() { run(through: 6, pacedFrom: 6) }
    func testScene07MyDay()     { run(through: 7, pacedFrom: 7) }
    func testScene08FestivalOff() { run(through: 8, pacedFrom: 8) }

    /// Runs scenes 1…`through`; scenes before `pacedFrom` go at full speed
    /// (setup only), the rest at viewer pace with timestamps.
    private func run(through last: Int, pacedFrom first: Int) {
        let scenes: [() -> Void] = [scene1Home, scene2Map, scene3FestivalChip, scene4BoothMenu,
                                    scene5Tracker, scene6FestivalList, scene7MyDay, scene8FestivalOff]
        for number in 1...last {
            paced = number >= first
            if paced { mark("scene-\(String(format: "%02d", number)) begin") }
            scenes[number - 1]()
            if paced {
                hold(1)
                mark("scene-\(String(format: "%02d", number)) end")
            }
        }
    }

    // MARK: - Scenes

    private func scene1Home() {
        app.launch()
        let card = element("parkio.festival.holidays.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout), "festival card missing on EPCOT home")
        hold(2.5)                                   // tonight's Candlelight narrator card
        scroll(.down, times: 3)                     // what else is on Home
        hold(1.5)
        scroll(.up, times: 3)
        XCTAssertTrue(card.isHittable)
    }

    private func scene2Map() {
        tapTab("Map")
        let map = app.maps.firstMatch
        XCTAssertTrue(map.waitForExistence(timeout: timeout), "map never appeared")
        hold(paced ? 4 : 1)                         // live wait times load and settle
        if paced {
            map.pinch(withScale: 1.5, velocity: 0.6) // a gentle zoom so labels are readable
            hold(2.5)
        }
    }

    private func scene3FestivalChip() {
        let chip = revealFestivalChip()
        tap(chip)
        XCTAssertTrue(anyFestivalPin().waitForExistence(timeout: timeout), "festival pins never appeared")
        hold(3)                                     // zoom-to-fit, rides dimmed
        // The bubble that holds booth 17 (Mele Kalikimaka) — tapping it zooms in.
        if let bubble = bubbleHoldingBooth17(), bubble.waitForExistence(timeout: 5) {
            tap(bubble)
            hold(2.5)
        }
    }

    private func scene4BoothMenu() {
        let pin = element("parkio.map.festival.booth.17")
        // Booth 17 may still sit inside a count bubble; each tap zooms in until it splits.
        var taps = 0
        while !(pin.exists && pin.isHittable), taps < 5, let bubble = bubbleHoldingBooth17(), bubble.isHittable {
            tap(bubble)
            taps += 1
            _ = pin.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(pin.exists, "booth pin 17 never appeared")
        tap(pin)
        let sheet = element("parkio.map.festival.sheet")
        XCTAssertTrue(sheet.waitForExistence(timeout: timeout), "booth sheet did not open")
        hold(2.5)

        // Scroll the menu slowly to the cookie and Melon Breeze rows.
        var heldCookie = false
        for _ in 0..<10 {
            let cookie = app.staticTexts["Coffee-Mocha Cookie"]
            let melon = app.staticTexts["Melon Breeze"]
            if cookie.exists, cookie.isHittable, !heldCookie { hold(2); heldCookie = true }
            if melon.exists, melon.isHittable { hold(2.5); break }
            scrollSheet()
        }
    }

    private func scene5Tracker() {
        // Wished, on the booth sheet.
        let wished = app.descendants(matching: .any).matching(NSPredicate(
            format: "label BEGINSWITH 'Wished, Coffee-Mocha Cookie'")).firstMatch
        XCTAssertTrue(wished.waitForExistence(timeout: timeout), "Wished toggle for the cookie missing")
        if !wished.isHittable { scrollSheet() }
        tap(wished)
        hold(1.5)

        // Close the sheet, then open the item from the festival list.
        let sheet = element("parkio.map.festival.sheet")
        if sheet.exists {
            sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)),
                       withVelocity: .default, thenHoldForDuration: 0)
        }
        tapTab("Home")
        let card = element("parkio.festival.holidays.homeCard")
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        tap(card)
        search("Coffee-Mocha")
        let row = element("parkio.festival.holidays.item")
        // On a small screen the matching booth starts below the fold; scroll to it.
        for _ in 0..<6 where !(row.exists && row.isHittable) { scroll(.down, times: 1) }
        XCTAssertTrue(row.waitForExistence(timeout: timeout) && row.isHittable, "cookie item not listed")
        hold(2)
        tap(row)

        XCTAssertTrue(element("parkio.festival.item.screen").waitForExistence(timeout: timeout))
        hold(2)
        tap(element("parkio.festival.item.tasted"))
        tap(element("parkio.festival.item.favorite"))
        hold(1)
        tap(element("parkio.rating.mine"))
        tap(element("parkio.rating.option5"))
        hold(1.5)

        // The note; the photo picker is skipped.
        let notes = element("parkio.festival.item.notes")
        for _ in 0..<6 where !(notes.exists && notes.isHittable) { scroll(.down, times: 1) }
        tap(notes)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10), "the notes field did not take focus")
        app.typeText("Worth the line.")
        hold(2.5)
        tap(element("parkio.festival.item.notesDone"))   // closes the keyboard
        app.navigationBars.buttons.firstMatch.tap()
        hold(1)
    }

    private func scene6FestivalList() {
        let searchField = app.textFields["parkio.festival.holidays.search"]
        for _ in 0..<12 where !(searchField.exists && searchField.isHittable) { scroll(.down, times: 1) }
        hold(1.5)
        // Replace the earlier search with "cookie".
        let clear = app.buttons["Clear search"]
        if clear.exists { tap(clear) }
        tap(searchField)
        searchField.typeText("cookie")
        hold(1.5)
        searchField.typeText("\n")                  // closes the keyboard
        hold(1)
        tap(element("parkio.festival.holidays.filter.cookieStroll"))
        hold(2)
        tap(element("parkio.festival.holidays.filter.tasted"))
        hold(2.5)                                   // "Showing X of Y items"
        scroll(.up, times: 1)                       // the budget summary above the search
        hold(2.5)
    }

    private func scene7MyDay() {
        // Top of the festival screen: the Candlelight card and its calendar menu.
        for _ in 0..<30 where !element("parkio.festival.holidays.entertainment").isHittable { scroll(.up, times: 1) }
        hold(1.5)
        let addShow = app.descendants(matching: .any).matching(NSPredicate(
            format: "label BEGINSWITH 'Add Candlelight'")).firstMatch
        XCTAssertTrue(addShow.waitForExistence(timeout: timeout), "Candlelight calendar button missing")
        tap(addShow)
        hold(1.5)                                   // the showtime menu is open
        // Menu entries are buttons labelled with a time ("6:30 PM").
        let firstTime = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]{1,2}:[0-9]{2}.*")).firstMatch
        XCTAssertTrue(firstTime.waitForExistence(timeout: 5), "showtime menu did not open")
        tap(firstTime)
        hold(1.5)

        // A booth, with its plus button.
        let plus = element("parkio.festival.holidays.addBooth")
        for _ in 0..<30 where !(plus.exists && plus.isHittable) { scroll(.down, times: 1) }
        XCTAssertTrue(plus.exists && plus.isHittable, "booth plus button missing")
        hold(1.5)
        tap(plus)
        hold(1.5)

        tapTab("My Day")
        hold(3)
        scroll(.down, times: 1)
        hold(2)
    }

    private func scene8FestivalOff() {
        tapTab("Map")
        let chip = revealFestivalChip()
        hold(1.5)
        tap(chip)
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: anyFestivalPin())
        wait(for: [gone], timeout: timeout)
        hold(3)                                     // the map is back to normal
    }

    // MARK: - Helpers

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func anyFestivalPin() -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH 'parkio.map.festival.' AND NOT identifier BEGINSWITH 'parkio.map.festival.sheet'"
        )).firstMatch
    }

    private func bubbleHoldingBooth17() -> XCUIElement? {
        let bubble = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH 'parkio.map.festival.cluster' AND identifier CONTAINS 'mele-kalikimaka-holiday-kitchen'"
        )).firstMatch
        return bubble.exists ? bubble : nil
    }

    private func revealFestivalChip() -> XCUIElement {
        let chip = element("parkio.map.festivalChip")
        XCTAssertTrue(chip.waitForExistence(timeout: timeout), "the Festival chip is missing")
        let row = app.scrollViews.containing(.button, identifier: "parkio.map.festivalChip").firstMatch
        var swipes = 0
        while !chip.isHittable, swipes < 4 {
            row.swipeLeft(velocity: paced ? .slow : .default)
            swipes += 1
        }
        hold(1)
        return chip
    }

    private func tapTab(_ name: String) {
        let button = app.tabBars.buttons[name]
        XCTAssertTrue(button.waitForExistence(timeout: timeout), "\(name) tab missing")
        tap(button)
    }

    private func search(_ text: String) {
        // The field sits below the entertainment cards in a lazy list.
        let field = app.textFields["parkio.festival.holidays.search"]
        XCTAssertTrue(element("parkio.festival.holidays.entertainment").waitForExistence(timeout: timeout))
        for _ in 0..<15 where !(field.exists && field.isHittable) { scroll(.down, times: 1) }
        XCTAssertTrue(field.exists && field.isHittable, "search field missing")
        tap(field)
        field.typeText(text)
        hold(1)
        field.typeText("\n")
        hold(1)
    }

    /// One slow, fixed-length drag; `.down` moves further down the page.
    private func scroll(_ direction: ScrollDirection, times: Int) {
        for _ in 0..<times {
            let start: CGFloat = direction == .down ? 0.80 : 0.30
            let end: CGFloat   = direction == .down ? 0.35 : 0.75
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: start))
                .press(forDuration: 0.1,
                       thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: end)),
                       withVelocity: paced ? .slow : .default, thenHoldForDuration: 0.2)
            hold(0.6)
        }
    }

    /// A short slow drag inside the half-height booth sheet.
    private func scrollSheet() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.86))
            .press(forDuration: 0.1,
                   thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.70)),
                   withVelocity: paced ? .slow : .default, thenHoldForDuration: 0.2)
        hold(0.6)
    }

    private enum ScrollDirection { case up, down }

    /// Stillness for the viewer; skipped while only setting a scene up.
    private func hold(_ seconds: TimeInterval) {
        guard paced else { return }
        Thread.sleep(forTimeInterval: seconds)
    }

    /// About a second before and after a tap.
    private func tap(_ element: XCUIElement) {
        hold(1)
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "nothing to tap")
        element.tap()
        hold(1)
    }

    /// Appends "<name> <unix time>" so the full take can be cut into clips.
    private func mark(_ name: String) {
        let path = ProcessInfo.processInfo.environment["PARKIO_DEMO_MARKS"] ?? "/tmp/parkio-demo-marks.txt"
        let line = "\(name) \(Date().timeIntervalSince1970)\n"
        if let handle = FileHandle(forWritingAtPath: path) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? line.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }
}
