// LightningLaneLabelTests.swift — the Lightning Lane label is static everywhere.
//
// No view may read the live `lightningLaneAvailable` flag (it stays in the model for
// future use); Home cards and the map sheet use the same LightningLaneLabel as the list.

import XCTest
import SwiftUI
@testable import Parkio

@MainActor
final class LightningLaneLabelTests: XCTestCase {

    private let sourceRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Parkio")

    private func swiftFiles(under folders: [String]) -> [URL] {
        var urls: [URL] = []
        for folder in folders {
            let dir = sourceRoot.appendingPathComponent(folder)
            let walker = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil)
            while let url = walker?.nextObject() as? URL { if url.pathExtension == "swift" { urls.append(url) } }
        }
        return urls
    }

    func testNoViewReadsTheLiveLightningLaneFlag() throws {
        let files = swiftFiles(under: ["Views", "Features"])
        if files.isEmpty { throw XCTSkip("source tree not readable from this runner") }
        for url in files {
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertFalse(text.contains("lightningLaneAvailable"), "\(url.lastPathComponent) reads the live flag")
            XCTAssertFalse(text.contains("LightningLanePill"), "\(url.lastPathComponent) still uses the live pill")
        }
    }

    func testHomeCardsAndTheMapSheetUseTheStaticLabel() throws {
        let expected = [
            "Views/Home/HomeComponents.swift",
            "Views/Home/HomeDashboardComponents.swift",
            "Views/Home/AttractionsListView.swift",
            "Features/Map/Views/RideMapSheetContent.swift",
        ]
        for path in expected {
            let url = sourceRoot.appendingPathComponent(path)
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { throw XCTSkip("source not readable") }
            XCTAssertTrue(text.contains("LightningLaneLabel(stableID:"), "\(path) lacks the static label")
        }
    }

    func testAMultiPassRideReadsMultiPassAndASinglePassRideSinglePass() {
        let spaceMountain = "Magic Kingdom|Tomorrowland|Space Mountain"
        let dwarfs = "Magic Kingdom|Fantasyland|Seven Dwarfs Mine Train"
        XCTAssertEqual(LightningLaneLabel(stableID: spaceMountain).tier.rowLabel, "Multi Pass")
        XCTAssertEqual(LightningLaneLabel(stableID: dwarfs).tier.rowLabel, "Single Pass")
        XCTAssertNil(LightningLaneLabel(stableID: "Magic Kingdom|Tomorrowland|Astro Orbiter").tier.rowLabel)
        XCTAssertNil(LightningLaneLabel(stableID: "nope").tier.rowLabel)
    }

    func testTheLabelDrawsForMultiPassAndNothingForNone() {
        func size(_ tier: LightningLaneTier) -> CGSize {
            let renderer = ImageRenderer(content: LightningLaneLabel(tier: tier))
            renderer.scale = 1
            return renderer.uiImage?.size ?? .zero
        }
        XCTAssertGreaterThan(size(.multiPass).width, 20)
        XCTAssertGreaterThan(size(.singlePass).width, size(.multiPass).width - 1)
        XCTAssertEqual(size(.none), .zero)
    }
}

// MARK: - Home "Up Next" rows

@MainActor
final class UpNextLightningLaneTests: XCTestCase {

    private func width(_ stableID: String) -> CGFloat {
        let renderer = ImageRenderer(content:
            HomeRidePreviewCaption(land: "Tomorrowland", statusText: "Short", statusColor: .green, stableID: stableID)
                .fixedSize())
        renderer.scale = 1
        return renderer.uiImage?.size.width ?? 0
    }

    func testAMultiPassRideDrawsTheLabelAndANoTierRideDoesNot() {
        let multi = width("Magic Kingdom|Tomorrowland|Space Mountain")
        let none  = width("Magic Kingdom|Tomorrowland|Astro Orbiter")
        XCTAssertGreaterThan(none, 0)
        XCTAssertGreaterThan(multi, none + 20, "the Multi Pass capsule should add width")
    }

    func testTheRowUsesTheStaticLabelAndNotTheLiveFlag() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Parkio/Views/Home/HomeDashboardComponents.swift")
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { throw XCTSkip("source not readable") }
        XCTAssertTrue(text.contains("LightningLaneLabel(stableID: stableID)"))
        XCTAssertTrue(text.contains("stableID: ride.id"))
        XCTAssertFalse(text.contains("lightningLaneAvailable"))
    }
}
