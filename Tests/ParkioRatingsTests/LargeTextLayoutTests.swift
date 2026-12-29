// LargeTextLayoutTests.swift — at the largest accessibility text size nothing may be
// wider than the screen, and no text may be squeezed to a letter a line.
//
// A view that is too wide shifts its whole page off the left edge, as the festival item
// page did; one that is squeezed grows very tall, as "No ratings yet" did.

import SwiftData
import SwiftUI
import XCTest
@testable import Parkio

@MainActor
final class LargeTextLayoutTests: XCTestCase {

    private var container: ModelContainer!
    private var store: MyDayStore!
    private var ride: Ride!

    override func setUp() async throws {
        let schema = Schema([Ride.self, RideLog.self, WaitTimeCache.self, ParkVisit.self])
        container = try ModelContainer(for: schema,
                                       configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true))
        store = MyDayStore(saveURL: FileManager.default.temporaryDirectory.appending(path: "Large-\(UUID().uuidString).json"))
        ride = Ride(id: "Magic Kingdom|Fantasyland|Seven Dwarfs Mine Train", name: "Seven Dwarfs Mine Train",
                    park: "Magic Kingdom", land: "Fantasyland", order: 0)
        container.mainContext.insert(ride)
    }

    /// The size a view takes when it is offered `width`.
    private func size<V: View>(_ view: V, width: CGFloat, text: DynamicTypeSize = .accessibility5) -> CGSize {
        let host = UIHostingController(rootView: view
            .environment(store)
            .modelContainer(container)
            .dynamicTypeSize(text))
        host.safeAreaRegions = []
        return host.sizeThatFits(in: CGSize(width: width, height: 10_000))
    }

    /// On the narrowest and the usual iPhone, less the 16 pt page margins.
    private func assertFits<V: View>(_ name: String, maxHeight: CGFloat, _ view: V,
                                     file: StaticString = #filePath, line: UInt = #line) {
        for screen in [375, 402] as [CGFloat] {
            let width = screen - 2 * AppSpacing.screenEdge
            let size = size(view, width: width)
            XCTAssertLessThanOrEqual(size.width, width + 0.5, "\(name) is wider than a \(Int(screen)) pt screen", file: file, line: line)
            XCTAssertLessThan(size.height, maxHeight, "\(name) is squeezed on a \(Int(screen)) pt screen", file: file, line: line)
        }
    }

    private func liveState(_ minutes: Int) -> LiveRideState {
        LiveRideState(id: ride.id, name: ride.name, land: ride.land, parkId: "magic-kingdom", status: .operating,
                      waitMinutes: minutes, singleRiderWaitMinutes: nil, lightningLaneAvailable: false,
                      trend: .falling, trendDeltaMinutes: -10, fetchedAt: Date(), isStale: false)
    }

    func testHomeHeader() {
        for park in [Park.magicKingdom, .californiaAdventure] {
            assertFits("the Home header", maxHeight: 900,
                       HomeHeaderView(park: park, crowdLevel: .packed, lastUpdatedText: "Just now"))
        }
    }

    func testBestNextRideCard() {
        assertFits("the Best Next Ride card", maxHeight: 1_700,
                   HomeBestNextRideCard(ride: ride, state: liveState(125), park: .magicKingdom, distanceMeters: 340,
                                        showFirstRideNudge: true, onShowOnMap: {}))
    }

    func testHomeFiltersAndMyDayCard() {
        assertFits("the Home shortcuts", maxHeight: 700,
                   HomeQuickFilterRow(openNowCount: 21, plannedCount: 3, totalRideCount: 22,
                                      onNearby: {}, onOpenNow: {}, onMyPlan: {}))
        var item = MyDayItem(title: "Seven Dwarfs Mine Train", type: .ride, parkId: "magic-kingdom", addedAt: Date())
        item.land = "Fantasyland"
        item.scheduledTime = Date()
        assertFits("the My Day card", maxHeight: 1_100,
                   HomeMyDayPreviewCard(previewItems: [item], remainingCount: 12, completedCount: 10,
                                        onTapItem: { _ in }, onTapSeeAll: {}, onAddItem: {}))
    }

    /// Ten times and a long name filled more than a screen on Home.
    func testAShowOnHome() {
        let times = (1...10).map { Date().addingTimeInterval(Double($0) * 1_800) }
        let entry = LiveShowEntry(id: "jammitors", name: "JAMMitors", isMeet: false, times: times,
                                  labels: times.indices.map { "1\($0 % 3):30 PM" })
        assertFits("a show on Home", maxHeight: 420, ShowEntryRow(entry: entry, park: .epcot, isPreview: true))
        // The full list still has every time.
        let width = 375 - 2 * AppSpacing.screenEdge
        XCTAssertGreaterThan(size(ShowEntryRow(entry: entry, park: .epcot), width: width).height,
                             size(ShowEntryRow(entry: entry, park: .epcot, isPreview: true), width: width).height + 100)
    }

    func testPlannedDays() throws {
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: Date()))
        store.addDay(PlanDay(key: PlanDates.key(for: tomorrow), parkId: Park.californiaAdventure.backendId))
        // The days are one button here, so more of them don't make it taller.
        let first = store.upcomingDays[0].key
        assertFits("the day button", maxHeight: 400, PlanDayStrip(selection: .constant(first), onAddDay: {}))
        let oneDay = size(PlanDayStrip(selection: .constant(first), onAddDay: {}), width: 375).height
        for offset in 2...5 {
            let date = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: offset, to: Date()))
            store.addDay(PlanDay(key: PlanDates.key(for: date), parkId: Park.magicKingdom.backendId))
        }
        XCTAssertEqual(size(PlanDayStrip(selection: .constant(first), onAddDay: {}), width: 375).height, oneDay, accuracy: 1)
        assertFits("a planned day", maxHeight: 2_200,
                   PlannedDayCard(day: store.upcomingDays[0], onBrowse: {}, onChangeDate: {}, onDelete: {}))
    }

    func testRatingRows() async {
        let zero = """
        {"venueKey":"ep-le-cellier","ratingCount":0,"overallAverage":null,
         "tasteAverage":null,"tasteCount":0,"valueAverage":null,"valueCount":0,
         "qualityAverage":null,"qualityCount":0}
        """
        let model = CommunityRatingViewModel(venueKey: "ep-le-cellier", service: makeService(FakeTransport(status: 200, body: zero)))
        model.loadIfNeeded()
        for _ in 0..<100 {
            if case .zero = model.load { break }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        guard case .zero = model.load else { return XCTFail("the unrated state did not load") }

        // Both rows, inside a List row's margins.
        let rows = CommunityRatingRows(model: model, accentColor: AppColor.brandPrimary)
            .padding(.horizontal, 20)
        assertFits("the rating rows", maxHeight: 620, rows)

        // At the default size the labels take what they need: "All Ratings:" was cut.
        let usual = size(rows, width: 343, text: .large)
        XCTAssertLessThanOrEqual(usual.width, 343)
        XCTAssertLessThan(usual.height, 110, "a rating row wraps at the default text size")
    }

    func testFlowRowWrapsAndNeverOverflows() {
        let pills = FlowRow(spacing: 6) {
            ForEach(["Drink", "Plant-based", "Holiday Cookie Stroll", "21+ option"], id: \.self) { Text($0) }
        }
        let oneLine = size(pills, width: 1_000, text: .large), wrapped = size(pills, width: 160, text: .large)
        XCTAssertLessThanOrEqual(wrapped.width, 160)
        XCTAssertGreaterThan(wrapped.height, oneLine.height * 1.9)
    }

    func testNothingStacksAtTheDefaultSize() {
        let row = AdaptiveStack { Text("One"); AdaptiveSpacer(); Text("Two") }
        XCTAssertLessThan(size(row, width: 300, text: .xxxLarge).height, size(row, width: 300).height / 2)
    }

    func testASmallButtonTakesTapsIn44Points() {
        let cross = CGRect(x: 100, y: 200, width: 20, height: 20)
        XCTAssertEqual(MinimumTapArea().path(in: cross).boundingRect, CGRect(x: 88, y: 188, width: 44, height: 44))
        // A big one keeps its own size.
        let wide = CGRect(x: 0, y: 0, width: 200, height: 60)
        XCTAssertEqual(MinimumTapArea().path(in: wide).boundingRect, wide)
    }
}
