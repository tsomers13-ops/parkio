import XCTest

/// Links on Home wear the park's colour. Some were always the app's blue, next to EPCOT's teal.
final class ParkLinkColorUITests: XCTestCase {

    private let teal = [0x09, 0x6A, 0x97]       // EPCOT's accent in light mode
    private let appBlue = [0x1C, 0x4D, 0xFF]    // AppColor.brandPrimary in light mode

    /// How many pixels of the element are the colour, give or take what drawing it changes.
    private func pixels(of color: [Int], in element: XCUIElement) throws -> Int {
        let image = try XCTUnwrap(element.screenshot().image.cgImage)
        var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: &data, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return stride(from: 0, to: data.count, by: 4).filter { i in
            (0..<3).allSatisfy { abs(Int(data[i + $0]) - color[$0]) <= 8 }
        }.count
    }

    func testHomeLinksAreInEpcotsColour() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-parkio-uitests", "-parkio-select-epcot", "-parkio-suppress-location",
                               "-hasSeenSmartExplanation", "YES", "-com.disneytracker.appearanceMode", "light"]
        app.launch()
        for name in ["Log park day", "See All", "Open My Day"] {
            let link = app.buttons[name].firstMatch
            _ = link.waitForExistence(timeout: 20)
            for _ in 0..<12 where !(link.exists && link.isHittable && link.frame.maxY < app.frame.height - 120) {
                let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.7))
                from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.45)),
                           withVelocity: .fast, thenHoldForDuration: 0.2)
            }
            XCTAssertTrue(link.exists && link.isHittable, "\(name) is missing")
            // Home grows while its live sections load.
            var last = CGRect.null
            for _ in 0..<10 where link.frame != last { last = link.frame; sleep(1) }
            XCTAssertGreaterThan(try pixels(of: teal, in: link), 20, "\(name) isn't in EPCOT's colour")
            XCTAssertLessThan(try pixels(of: appBlue, in: link), 5, "\(name) is still the app's blue")
        }
    }
}
