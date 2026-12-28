// EpcotArts2027.swift — the 2027 EPCOT International Festival of the Arts.
//
// Dates: Disney Parks Blog, December 21, 2026 ("2027 EPCOT International Festival of the
// Arts: Dates and Offerings Revealed"): January 15 through March 1, 2027, with 19 Food
// Studios. As of December 28, 2026 Disney had not published the 2027 Food Studio list,
// menus, prices or map, so nothing is loaded and the festival is not offered anywhere yet.
//
// To switch it on, load what is published (see the steps in Festival.swift). It appears by
// itself from `shownFrom`, or from the first day when that is nil. Shared ratings also need
// this id and its item ids on parkio.info (lib/festivalRatings.ts); until then the item
// screen says ratings aren't available.

import Foundation

extension Festival {

    static let epcotArts2027 = Festival(
        id: "epcot-festival-of-the-arts-2027",
        name: "Festival of the Arts",
        symbol: "paintpalette.fill",
        firstDay: FestivalDay(2027, 1, 15),
        lastDay: FestivalDay(2027, 3, 1),
        areas: Festival.epcotAreas
    )
}
