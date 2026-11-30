// EpcotHolidayFestivalMap.swift — where the festival's booths and shows go on
// the EPCOT map, following the official festival map board.
//
// The board numbers 22 Holiday Kitchens (1…22) and letters 14 show spots
// (A…N). Booths the board doesn't number (carts, quick-service spots,
// Joffrey's) get unnumbered pins.
//
// Coordinates: no precise coordinates are invented. Every pin is anchored on
// a venue or pavilion coordinate already in MapCoordinates.json and nudged a
// few metres where booths share a spot (`north` / `east`, in metres). A pin
// anchored on the venue it is named after is `exact`; every other pin is an
// estimate placed from the board and the nearest pavilion venues.
//
// Everything here is only shown through December 30, 2026.

import Foundation
import CoreLocation

extension EpcotHolidayFestival {

    /// First day of the festival: November 27, 2026 (Orlando time).
    static let firstDay = DateComponents(year: 2026, month: 11, day: 27)

    /// True from the first festival day through the end of December 30, 2026,
    /// Orlando time — when the map's Festival chip is offered.
    static func isInFestivalDates(on date: Date = Date()) -> Bool {
        guard let first = orlando.date(from: firstDay) else { return false }
        return date >= first && isActive(on: date)
    }
}

/// One festival pin on the map: a booth or a lettered show spot.
struct FestivalMapPin: Identifiable {
    enum Kind {
        case booth(HolidayFestivalBooth)
        case show(HolidayFestivalShowSpot)
    }

    let id: String
    let name: String
    let coordinate: CLLocationCoordinate2D
    let kind: Kind
    /// True when the pin is anchored on the venue it is named after.
    let exact: Bool

    /// The number (booths) or letter (shows) printed on the pin; nil for
    /// booths the board doesn't number.
    var label: String? {
        switch kind {
        case .booth(let booth): return booth.mapNumber.map(String.init)
        case .show(let spot):   return spot.letter
        }
    }
}

enum EpcotHolidayFestivalMap {

    // MARK: Placement table

    /// How a pin is placed: a point between one or two MapCoordinates.json
    /// venues (`lerp` runs from the first toward the second), plus a nudge.
    private struct Placement {
        let anchors: [String]          // MapCoordinates.json venue names (rideName)
        var lerp: Double = 0           // 0 = first anchor, 1 = second anchor
        var north: Double = 0          // metres
        var east: Double = 0           // metres
        var exact: Bool = false
    }

    /// Anchors used more than once.
    private static let entrance = ["La Poutinerie", "San Angel Inn Restaurante"]       // World Showcase entrance plaza
    private static let communiCore = ["GEO-82", "Guest Relations — World Celebration"]  // CommuniCore Hall / Plaza

    private static let boothPlacements: [String: Placement] = [
        // 1 … 3: World Discovery, The Odyssey, World Showcase entrance (Mexico side)
        "refreshment-station-hosted-by-coca-cola": Placement(anchors: ["Mission: SPACE Cargo Bay"], north: 30),
        "holiday-hearth-desserts":                 Placement(anchors: ["First Aid — Odyssey Center"]),
        "chestnuts-and-good-cheer-holiday-kitchen": Placement(anchors: entrance, lerp: 0.5, east: 40),
        // 4 … 15: around World Showcase, Mexico clockwise to Canada
        "las-posadas-holiday-kitchen":             Placement(anchors: ["San Angel Inn Restaurante"], north: 6, east: 14),
        "shanghai-holiday-kitchen":                Placement(anchors: ["Nine Dragons Restaurant"], east: 14),
        "refreshment-outpost-hosted-by-coca-cola": Placement(anchors: ["Refreshment Outpost"], exact: true),
        "bavaria-holiday-kitchen":                 Placement(anchors: ["Biergarten Restaurant"], north: 28, east: 6),
        "tuscany-holiday-kitchen":                 Placement(anchors: ["Tutto Italia Ristorante"]),
        "american-holiday-table":                  Placement(anchors: ["The American Adventure"], north: 14),
        "funnel-cake":                             Placement(anchors: ["The American Adventure"], north: 14, east: -34),   // toward Japan
        "shi-wasu-holiday-kitchen":                Placement(anchors: ["Katsura Grill"], north: 14),
        "tangierine-cafe-flavors-of-the-medina":   Placement(anchors: ["Tangierine Café: Flavors of the Medina"], exact: true),
        "lchaim-holiday-kitchen":                  Placement(anchors: ["Tangierine Café: Flavors of the Medina", "Chefs de France"], lerp: 0.5),   // between Morocco and France
        "le-marche-de-noel-holiday-kitchen":       Placement(anchors: ["Chefs de France"], north: 10, east: -4),
        "yukon-holiday-kitchen":                   Placement(anchors: ["Le Cellier Steakhouse"], north: 12),
        // 16 … 18: World Showcase entrance, Canada side
        "swirled-showcase":                        Placement(anchors: entrance, lerp: 0.5, east: -20),
        "mele-kalikimaka-holiday-kitchen":         Placement(anchors: entrance, lerp: 0.5, east: -50),
        "holiday-sweets-and-treats":               Placement(anchors: entrance, lerp: 0.5, east: -80),
        // 19, 20: down the walkway toward Imagination!
        "diwali-holiday-kitchen":                  Placement(anchors: ["La Poutinerie", "Journey Into Imagination With Figment"], lerp: 0.40),
        "nochebuena-cocina":                       Placement(anchors: ["La Poutinerie", "Journey Into Imagination With Figment"], lerp: 0.70),
        // 21, 22: CommuniCore
        "seasons-eatings":                         Placement(anchors: communiCore, lerp: 0.5, north: 20),
        "experimental-prototype-cookies-of-tomorrow": Placement(anchors: ["Guest Relations — World Celebration"], north: -10),
        // Booths the board doesn't number
        "connections-cafe":                        Placement(anchors: ["Connections Eatery"], east: 30),
        "connections-eatery":                      Placement(anchors: ["Connections Eatery"], exact: true),
        "sunshine-seasons":                        Placement(anchors: ["Sunshine Seasons"], exact: true),
        "norway-cart":                             Placement(anchors: ["Akershus Royal Banquet Hall"], north: -12, east: -24),
        "sommerfest":                              Placement(anchors: ["Sommerfest"], exact: true),
        "regal-eagle-smokehouse":                  Placement(anchors: ["Regal Eagle Smokehouse: Craft Drafts & Barbecue"], exact: true),
        "block-and-hans":                          Placement(anchors: ["Block & Hans"], exact: true),
        "uk-beer-cart":                            Placement(anchors: ["UK Beer Cart"], exact: true),
        "la-poutinerie-hosted-by-air-canada":      Placement(anchors: ["La Poutinerie"], exact: true),
        "joffreys-coffee-and-tea-company":         Placement(anchors: entrance, lerp: 0.5, north: -30, east: -5),   // four locations; one pin at the entrance
    ]

    private static let showPlacements: [String: Placement] = [
        "A": Placement(anchors: ["First Aid — Odyssey Center"], east: 34),                       // Goofy, The Odyssey
        "B": Placement(anchors: ["San Angel Inn Restaurante"], north: -14, east: -18),           // Mexico
        "C": Placement(anchors: ["Akershus Royal Banquet Hall"], north: 20, east: -24),                // Norway
        "D": Placement(anchors: ["Nine Dragons Restaurant"], east: -24),                         // China
        "E": Placement(anchors: ["Biergarten Restaurant"], north: 8, east: -34),                // Germany
        "F": Placement(anchors: ["Tutto Italia Ristorante"], north: 34),                         // Italy
        "G": Placement(anchors: ["The American Adventure"], north: 42),                          // America Gardens Theatre
        "H": Placement(anchors: ["Takumi-Tei"], north: 22),                                      // Japan
        "I": Placement(anchors: ["Tangierine Café: Flavors of the Medina", "Chefs de France"], lerp: 0.5, north: 20, east: 36),
        "J": Placement(anchors: ["Chefs de France"], north: -8, east: 32),                       // France
        "K": Placement(anchors: ["Rose & Crown Pub"], east: 40),                                 // United Kingdom
        "L": Placement(anchors: ["Le Cellier Steakhouse"], north: -18, east: 18),                // Canada
        "M": Placement(anchors: communiCore, lerp: 0.5, north: -8, east: -20),                   // CommuniCore Plaza Stage
        "N": Placement(anchors: ["Guest Relations — World Celebration"], east: 36),              // CommuniCore Hall
    ]

    // MARK: Pins

    /// Venue name → coordinate, from the EPCOT entries in MapCoordinates.json.
    static func venueCoordinates() -> [String: CLLocationCoordinate2D] {
        var result: [String: CLLocationCoordinate2D] = [:]
        for annotation in MapCoordinateService().annotations(for: "epcot") {
            result[annotation.rideName] = annotation.coordinate
        }
        return result
    }

    private static func coordinate(for placement: Placement,
                                   venues: [String: CLLocationCoordinate2D]) -> CLLocationCoordinate2D? {
        let points = placement.anchors.compactMap { venues[$0] }
        guard points.count == placement.anchors.count, let first = points.first else { return nil }
        var lat = first.latitude, lon = first.longitude
        if points.count > 1 {
            let second = points[1]
            lat += (second.latitude - first.latitude) * placement.lerp
            lon += (second.longitude - first.longitude) * placement.lerp
        }
        lat += placement.north / 111_320
        lon += placement.east / (111_320 * cos(lat * .pi / 180))
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    /// Every booth and show pin, in booth-then-show order. A pin whose anchor
    /// venue is missing from the coordinate file is left out (never guessed).
    static func pins(venues: [String: CLLocationCoordinate2D] = venueCoordinates()) -> [FestivalMapPin] {
        var pins: [FestivalMapPin] = []
        for booth in EpcotHolidayFestival.booths {
            guard let placement = boothPlacements[booth.id],
                  let point = coordinate(for: placement, venues: venues) else { continue }
            pins.append(FestivalMapPin(id: boothPinID(booth), name: booth.name, coordinate: point,
                                       kind: .booth(booth), exact: placement.exact))
        }
        for spot in EpcotHolidayFestival.showSpots {
            guard let placement = showPlacements[spot.letter],
                  let point = coordinate(for: placement, venues: venues) else { continue }
            pins.append(FestivalMapPin(id: showPinID(spot), name: spot.name, coordinate: point,
                                       kind: .show(spot), exact: false))
        }
        return pins
    }

    /// Every pin, computed once (placing them reads the coordinate file).
    static let allPins: [FestivalMapPin] = pins()

    static let boothPinPrefix = "festival:booth:"
    static let showPinPrefix  = "festival:show:"

    static func boothPinID(_ booth: HolidayFestivalBooth) -> String { boothPinPrefix + booth.id }
    static func showPinID(_ spot: HolidayFestivalShowSpot) -> String { showPinPrefix + spot.letter }

    static func isFestivalPinID(_ id: String) -> Bool {
        id.hasPrefix(boothPinPrefix) || id.hasPrefix(showPinPrefix)
    }

    /// The pins that are estimates, for the list in the change summary.
    static func estimatedPinNames(venues: [String: CLLocationCoordinate2D] = venueCoordinates()) -> [String] {
        pins(venues: venues).filter { !$0.exact }.map { pin in
            switch pin.kind {
            case .booth: return pin.name
            case .show(let spot): return "\(spot.letter) · \(spot.name)"
            }
        }
    }

    // MARK: Show details for a lettered spot

    /// Where a lettered spot's times live in the entertainment list.
    enum ShowSource {
        case section(title: String)
        case row(labelPrefix: String)
    }

    static func showSource(for spot: HolidayFestivalShowSpot) -> ShowSource? {
        switch spot.letter {
        case "A": return .row(labelPrefix: "Goofy as Santa")
        case "B": return .row(labelPrefix: "Mexico")
        case "C": return .row(labelPrefix: "Norway")
        case "D": return .row(labelPrefix: "China")
        case "E": return .row(labelPrefix: "Germany")
        case "F": return .row(labelPrefix: "Italy")
        case "G": return .section(title: EpcotHolidayFestival.candlelightTitle)
        case "H": return .row(labelPrefix: "Japan")
        case "I": return .row(labelPrefix: "Between Morocco and France")
        case "J": return .row(labelPrefix: "France")
        case "K": return .row(labelPrefix: "United Kingdom")
        case "L": return .row(labelPrefix: "Canada")
        case "M": return .section(title: "JOYFUL!")
        case "N": return .row(labelPrefix: "Santa Claus")
        default:  return nil
        }
    }

    /// The show's row or section from the entertainment list.
    static func showEntry(for spot: HolidayFestivalShowSpot)
        -> (title: String, text: String, row: HolidayShowRow?, section: HolidayShowSection?)? {
        switch showSource(for: spot) {
        case .row(let prefix)?:
            guard let row = EpcotHolidayFestival.entertainment.flatMap(\.rows)
                .first(where: { $0.label.hasPrefix(prefix) }) else { return nil }
            return (row.label, row.text, row, nil)
        case .section(let title)?:
            guard let section = EpcotHolidayFestival.entertainment.first(where: { $0.title == title }) else { return nil }
            return (section.title, section.intro ?? "", nil, section)
        case nil:
            return nil
        }
    }
}
