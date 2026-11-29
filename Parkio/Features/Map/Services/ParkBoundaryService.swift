// ParkBoundaryService.swift — Park boundary polygons for the map outline.
//
// ParkBoundaries.json holds closed [lat, lon] rings per park backendId,
// sourced from OpenStreetMap (tourism=theme_park) — see the "_source" note in
// the file. Keys starting with "_" are documentation and are skipped.
// The outline is cosmetic; a missing or unreadable file just means no outline.

import Foundation
import CoreLocation

struct ParkBoundaryService {

    private let ringsByPark: [String: [[CLLocationCoordinate2D]]]

    init(bundle: Bundle = .main) {
        guard let url  = bundle.url(forResource: "ParkBoundaries", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let raw  = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            ringsByPark = [:]
            return
        }
        var result: [String: [[CLLocationCoordinate2D]]] = [:]
        for (key, value) in raw where !key.hasPrefix("_") {
            guard let rings = value as? [[[Double]]] else { continue }
            result[key] = rings.map { ring in
                ring.compactMap { pair in
                    pair.count == 2
                        ? CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1])
                        : nil
                }
            }.filter { $0.count >= 3 }
        }
        ringsByPark = result
    }

    func rings(for parkId: String) -> [[CLLocationCoordinate2D]] {
        ringsByPark[parkId] ?? []
    }

    static let shared = ParkBoundaryService()
}
