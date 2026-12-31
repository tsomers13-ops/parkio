// ParkLinkColorTests.swift — links on Home wear the park's colour. Some were always the
// app's blue, next to EPCOT's teal.

import SwiftUI
import XCTest
@testable import Parkio

@MainActor
final class ParkLinkColorTests: XCTestCase {

    private func bytes(_ color: Color) -> [Int] {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
            .getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b].map { Int(($0 * 255).rounded()) }
    }

    /// How many pixels of the drawn view are within a step or two of `color`.
    private func pixels<V: View>(of color: Color, in view: V, park: Park) throws -> Int {
        // In a window, like the app: drawn on its own, a view doesn't get the tint.
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 360, height: 400))
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = UIHostingController(rootView: view.padding().background(Color.white)
            .tint(park.accentColor).environment(\.tintPark, park))
        window.isHidden = false
        window.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.preferredRange = .standard
        let picture = UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        window.isHidden = true
        let image = try XCTUnwrap(picture.cgImage)
        var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try XCTUnwrap(CGContext(
            data: &data, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let want = bytes(color)
        return stride(from: 0, to: data.count, by: 4).filter { i in
            (0..<3).allSatisfy { abs(Int(data[i + $0]) - want[$0]) <= 3 }
        }.count
    }

    func testHomeLinksAreInTheParksColour() throws {
        let header = HomeSectionHeader(title: "Up Next", actionLabel: "See All", action: {})
        let myDay = HomeMyDayPreviewCard(previewItems: [], remainingCount: 0, completedCount: 0,
                                         onTapItem: { _ in }, onTapSeeAll: {}, onAddItem: {})
        for park in [Park.epcot, .animalKingdom] {
            for (name, view) in [("See All", AnyView(header)), ("the My Day card", AnyView(myDay)),
                                 ("Log park day", AnyView(HomeLogParkDayButton(action: {})))] {
                XCTAssertGreaterThan(try pixels(of: park.accentColor, in: view, park: park), 20,
                                     "\(name) isn't in \(park.shortName)'s colour")
                XCTAssertEqual(try pixels(of: AppColor.brandPrimary, in: view, park: park), 0,
                               "\(name) is still the app's blue at \(park.shortName)")
            }
        }
    }
}
