// EpcotArts2027.swift — the 2027 EPCOT International Festival of the Arts.
//
// Dates: Disney Parks Blog, December 21, 2026: January 15 through March 1, 2027. The food
// is in EpcotArts2027Menu.swift. It is shown from the day Disney published the menus, so
// guests can make a wish list ahead; Add to My Day waits for the first day by itself.
//
// Not loaded, because Disney has not published it: the festival map, so there are no pins
// or booth numbers. Shared ratings also need this id and its item ids on parkio.info
// (lib/festivalRatings.ts); until then the item screen says ratings aren't available.

import Foundation

extension Festival {

    static let epcotArts2027 = Festival(
        id: EpcotArts2027.festivalID,
        name: "Festival of the Arts",
        symbol: "paintpalette.fill",
        firstDay: FestivalDay(2027, 1, 15),
        lastDay: FestivalDay(2027, 3, 1),
        shownFrom: FestivalDay(2026, 12, 29),
        areas: Festival.epcotAreas,
        booths: EpcotArts2027.booths,
        menuNote: "Menus and prices from Disney, read December 29, 2026, and can change. Two prices for a beer or cider are for a small and a large pour.",
        trail: FestivalTrail(
            name: "Cuisine Walk",
            mark: "🎨",
            spokenMark: "Wonderful Walk of Colorful Cuisine item",
            symbol: "paintpalette.fill",
            summary: "Wonderful Walk of Colorful Cuisine: buy any five 🎨 items, then redeem your stamped passport at Deco Delights.",
            redemptionBoothID: "arts27-deco-delights"
        )
    )
}
