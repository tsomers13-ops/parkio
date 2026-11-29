// MapScreenshotUITests.swift — captures the Magic Kingdom and EPCOT maps
// for the CI artifact. These are screenshots, not behavior asserts.

import XCTest

final class MapScreenshotUITests: XCTestCase {

    func testCaptureMagicKingdomMap() {
        let shot = launchMap(selectEpcot: false)
        attach(shot, name: "magic-kingdom-map")
    }

    func testCaptureEpcotMap() {
        let shot = launchMap(selectEpcot: true)
        attach(shot, name: "epcot-map")
    }

    private func launchMap(selectEpcot: Bool) -> XCUIScreenshot {
        _ = launchMapApp(selectEpcot: selectEpcot)
        return XCUIScreen.main.screenshot()
    }

    private func launchMapApp(selectEpcot: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-parkio-uitests", "-parkio-open-map"]
        if selectEpcot {
            app.launchArguments += ["-parkio-select-epcot", "-parkio-show-services"]
        }
        app.launch()

        let mapTitle = app.navigationBars["Map"]
        XCTAssertTrue(mapTitle.waitForExistence(timeout: 25), "Map tab did not open")
        // Let the map finish framing the park before the shot.
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        return app
    }

    private func attach(_ screenshot: XCUIScreenshot, name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
