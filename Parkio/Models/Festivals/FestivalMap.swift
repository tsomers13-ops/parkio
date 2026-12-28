// FestivalMap.swift — where a festival's booths and shows go on the EPCOT map.
//
// Booths with a number on the official festival map get numbered pins, show spots get
// lettered ones, and booths the map doesn't number get small unnumbered pins.
//
// Coordinates: none are invented. Every pin is anchored on a venue or pavilion already in
// MapCoordinates.json (`FestivalPlacement`). A booth or spot with no placement, or whose
// anchor is missing from that file, has no pin. A pin on the venue it is named after is
// `exact`; one placed between or beside venues is not, and `estimatedPinNames` lists those.

import Foundation
import CoreLocation

/// Where a pin goes: a point between one or two MapCoordinates.json venues (`lerp` runs
/// from the first toward the second), plus a nudge in metres.
struct FestivalPlacement: Hashable, Sendable {
    let anchors: [String]          // MapCoordinates.json venue names (rideName)
    var lerp: Double = 0           // 0 = first anchor, 1 = second anchor
    var north: Double = 0          // metres
    var east: Double = 0           // metres
    var exact: Bool = false
}

/// One festival pin on the map: a booth or a lettered show spot.
struct FestivalMapPin: Identifiable {
    enum Kind {
        case booth(FestivalBooth)
        case show(FestivalShowSpot)
    }

    let id: String
    let name: String
    let coordinate: CLLocationCoordinate2D
    let kind: Kind
    /// True when the pin is anchored on the venue it is named after.
    let exact: Bool
    let festival: Festival

    /// The number (booths) or letter (shows) printed on the pin; nil for
    /// booths the festival map doesn't number.
    var label: String? {
        switch kind {
        case .booth(let booth): return booth.mapNumber.map(String.init)
        case .show(let spot):   return spot.letter
        }
    }
}

enum FestivalMap {

    /// Venue name → coordinate, from the EPCOT entries in MapCoordinates.json.
    static func venueCoordinates() -> [String: CLLocationCoordinate2D] {
        var result: [String: CLLocationCoordinate2D] = [:]
        for annotation in MapCoordinateService().annotations(for: "epcot") {
            result[annotation.rideName] = annotation.coordinate
        }
        return result
    }

    private static func coordinate(for placement: FestivalPlacement,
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

    /// Every booth and show pin of a festival, in booth-then-show order. A pin
    /// whose anchor venue is missing from the coordinate file is left out (never guessed).
    static func pins(for festival: Festival,
                     venues: [String: CLLocationCoordinate2D] = venueCoordinates()) -> [FestivalMapPin] {
        var pins: [FestivalMapPin] = []
        for booth in festival.booths {
            guard let placement = festival.boothPlacements[booth.id],
                  let point = coordinate(for: placement, venues: venues) else { continue }
            pins.append(FestivalMapPin(id: boothPinID(booth), name: booth.name, coordinate: point,
                                       kind: .booth(booth), exact: placement.exact, festival: festival))
        }
        for spot in festival.showSpots {
            guard let placement = festival.showPlacements[spot.letter],
                  let point = coordinate(for: placement, venues: venues) else { continue }
            pins.append(FestivalMapPin(id: showPinID(spot), name: spot.name, coordinate: point,
                                       kind: .show(spot), exact: placement.exact, festival: festival))
        }
        return pins
    }

    static let boothPinPrefix = "festival:booth:"
    static let showPinPrefix  = "festival:show:"

    static func boothPinID(_ booth: FestivalBooth) -> String { boothPinPrefix + booth.id }
    static func showPinID(_ spot: FestivalShowSpot) -> String { showPinPrefix + spot.letter }

    static func isFestivalPinID(_ id: String) -> Bool {
        id.hasPrefix(boothPinPrefix) || id.hasPrefix(showPinPrefix)
    }

    /// The pins that are estimates, for the change summary of a festival update.
    static func estimatedPinNames(for festival: Festival,
                                  venues: [String: CLLocationCoordinate2D] = venueCoordinates()) -> [String] {
        pins(for: festival, venues: venues).filter { !$0.exact }.map { pin in
            switch pin.kind {
            case .booth: return pin.name
            case .show(let spot): return "\(spot.letter) · \(spot.name)"
            }
        }
    }
}
