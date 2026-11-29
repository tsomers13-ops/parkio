// MapCoordinateService.swift — Loads ride map positions.
//
// Coordinates are loaded from MapCoordinates.json in the app bundle. The JSON
// is the single source of truth so coordinate fixes cannot drift from a stale
// embedded fallback.
//
// JSON format:
//   The top-level object maps park backendId keys → arrays of ride entries.
//   Keys prefixed with "_" (e.g. "_comment", "_coord_note") are documentation
//   annotations and are silently skipped by MapCoordinatesFile. Any valid park
//   key whose value cannot be decoded as [MapRideAnnotation] is also skipped
//   with a DEBUG warning rather than aborting the entire decode.
//
// ── CRITICAL: why MapCoordinatesFile does NOT use a single-value container ────
//
//   The JSON file contains a top-level "_comment" key whose value is a [String]
//   array. A single-value-container decode of [String: [MapRideAnnotation]] hits
//   "_comment", tries to decode [String] as [MapRideAnnotation], and throws —
//   causing try? in MapCoordinateService.init to swallow the error and fall back
//   to annotationsByPark = [:]. The result is zero annotations and zero map pins.
//
//   The keyed-container approach below iterates allKeys, skips any key that
//   starts with "_", and decodes each remaining value independently so a single
//   malformed entry can never destroy all other parks.

import Foundation
import MapKit

// MARK: - JSON root

private struct MapCoordinatesFile: Decodable {
    let parks: [String: [MapRideAnnotation]]

    // Dynamic CodingKey so we can iterate every key in the top-level object.
    private struct ParkKey: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { return nil }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: ParkKey.self)
        var result: [String: [MapRideAnnotation]] = [:]
        for key in container.allKeys {
            // Skip documentation / note fields ("_comment", "_coord_note", etc.).
            guard !key.stringValue.hasPrefix("_") else { continue }
            do {
                result[key.stringValue] = try container.decode([MapRideAnnotation].self, forKey: key)
            } catch {
                // A single undecodable park entry must not abort all other parks.
#if DEBUG
                print("⚠️ MapCoordinatesFile: failed to decode park '\(key.stringValue)': \(error)")
#endif
            }
        }
        self.parks = result
    }
}

// MARK: - Service

struct MapCoordinateService {

    private let annotationsByPark: [String: [MapRideAnnotation]]

    // MARK: - Init

    init(bundle: Bundle = .main) {
        if let url  = bundle.url(forResource: "MapCoordinates", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let file = try? JSONDecoder().decode(MapCoordinatesFile.self, from: data) {
            let parks = file.parks
#if DEBUG
            Self.validate(annotationsByPark: parks, source: "MapCoordinates.json")
            let allAnnotations = parks.values.flatMap { $0 }
            RideCoordinateTable.validatePriorityLookups(annotations: allAnnotations)
#endif
            annotationsByPark = parks
            return
        }
#if DEBUG
        print("⚠️ MapCoordinateService: MapCoordinates.json was not found or could not be decoded.")
#endif
        annotationsByPark = [:]
    }

    // MARK: - Public API

    func annotations(for parkId: String) -> [MapRideAnnotation] {
        annotationsByPark[parkId] ?? []
    }

    func annotation(forRideId rideId: String, parkId: String) -> MapRideAnnotation? {
        annotations(for: parkId).first { $0.id == rideId }
    }

    func hasCoordinates(for parkId: String) -> Bool {
        !(annotationsByPark[parkId]?.isEmpty ?? true)
    }

    static let shared = MapCoordinateService()

    // MARK: - Preview stub

    static func stub(for parkId: String = "magic-kingdom") -> MapCoordinateService {
        MapCoordinateService(preloaded: [
            parkId: [
                MapRideAnnotation.stub(id: "1", name: "Space Mountain",          lat: 28.4196, lon: -81.5759, category: .thrill),
                MapRideAnnotation.stub(id: "2", name: "Big Thunder Mountain",     lat: 28.4192, lon: -81.5838, category: .thrill),
                MapRideAnnotation.stub(id: "3", name: "Haunted Mansion",          lat: 28.4213, lon: -81.5833, category: .darkRide),
                MapRideAnnotation.stub(id: "4", name: "Pirates of the Caribbean", lat: 28.4191, lon: -81.5845, category: .darkRide),
                MapRideAnnotation.stub(id: "5", name: "it's a small world",       lat: 28.4218, lon: -81.5807, category: .family),
            ]
        ])
    }

    fileprivate init(preloaded: [String: [MapRideAnnotation]]) {
#if DEBUG
        Self.validate(annotationsByPark: preloaded, source: "preloaded coordinates")
#endif
        annotationsByPark = preloaded
    }
}

#if DEBUG
private extension MapCoordinateService {

    struct GeoBounds {
        let latitudeMin: Double
        let latitudeMax: Double
        let longitudeMin: Double
        let longitudeMax: Double

        func contains(latitude: Double, longitude: Double) -> Bool {
            latitude >= latitudeMin && latitude <= latitudeMax
                && longitude >= longitudeMin && longitude <= longitudeMax
        }
    }

    /// Validation windows. Hollywood Studios maxLat is 28.3615 so the verified
    /// Fantasmic! amphitheater coordinate (28.3612252) stays inside the window.
    static let roughParkBounds: [String: GeoBounds] = [
        "magic-kingdom": GeoBounds(
            latitudeMin: 28.4160, latitudeMax: 28.4230,
            longitudeMin: -81.5865, longitudeMax: -81.5750),
        "epcot": GeoBounds(
            latitudeMin: 28.3670, latitudeMax: 28.3765,
            longitudeMin: -81.5545, longitudeMax: -81.5450),
        "hollywood-studios": GeoBounds(
            latitudeMin: 28.3525, latitudeMax: 28.3615,
            longitudeMin: -81.5650, longitudeMax: -81.5560),
        "animal-kingdom": GeoBounds(
            latitudeMin: 28.3530, latitudeMax: 28.3630,
            longitudeMin: -81.5945, longitudeMax: -81.5860),
        "disneyland": GeoBounds(
            latitudeMin: 33.8090, latitudeMax: 33.8165,
            longitudeMin: -117.9240, longitudeMax: -117.9160),
        "california-adventure": GeoBounds(
            latitudeMin: 33.8040, latitudeMax: 33.8095,
            longitudeMin: -117.9240, longitudeMax: -117.9160),
    ]

    static func validate(annotationsByPark: [String: [MapRideAnnotation]], source: String) {
        var ids: [String: [String]] = [:]
        // Each coordinate key maps to the (id, category) pairs pinned there, so the
        // duplicate-coordinate check below (added for Priority 6) can distinguish a
        // true accidental duplicate (same category at the same coordinate — e.g. two
        // rides mistakenly pinned identically) from a verified co-located facility
        // (different categories sharing a coordinate/near-coordinate on purpose — e.g.
        // First Aid and Baby Care Center in the same building). Same category → still
        // a warning. Different categories → informational only, not a validation error.
        var coordinateOwners: [String: [(id: String, category: RideCategory)]] = [:]

        // Gate: only attractions with shouldAppearOnMap == true (mapPriority != nil) should
        // ever have a JSON entry. Using this set (rather than canonicalRideIDs / all seeded
        // attractions) prevents false "ID MISMATCH" warnings for non-map attractions like
        // Liberty Belle Riverboat (seed:false, map:3) and suppresses noisy "MISSING COORD"
        // warnings for character meets and non-map shows that intentionally have no pin.
        // Union with map-visible Shopping stableIDs (ShopMasterData) so Priority 5
        // shop pins are checked by this SAME validation rather than a duplicate one.
        // Priority 6 extends the same union with map-visible Guest Service stableIDs
        // (GuestServiceMasterData) — same reasoning, same single validation pipeline.
        let mapVisibleIDs = Set(RideMasterData.all.filter(\.shouldAppearOnMap).map(\.stableID))
            .union(ShopMasterData.all.filter(\.shouldAppearOnMap).map(\.stableID))
            .union(GuestServiceMasterData.all.filter(\.shouldAppearOnMap).map(\.stableID))

        for (parkId, annotations) in annotationsByPark {
            for annotation in annotations {
                ids[annotation.id, default: []].append(parkId)

                // Wrong park assignment: annotation listed under a different parkId key than its own.
                if annotation.parkId != parkId {
                    print("⚠️ MapCoordinateService[\(source)]: WRONG PARK — \(annotation.id) has parkId=\(annotation.parkId) but is listed under '\(parkId)'.")
                }

                // ID mismatch: annotation id not in the map-visible master-data set.
                // This fires for stale entries (attraction removed from master data),
                // entries with wrong park casing, wrong land name, or wrong ride name.
                // It will NOT fire for attractions that are seeded but intentionally
                // excluded from the map (mapPriority == nil) — those simply have no entry.
                if !mapVisibleIDs.contains(annotation.id) {
                    print("⚠️ MapCoordinateService[\(source)]: ID MISMATCH — '\(annotation.id)' [\(annotation.rideName)] is not a map-visible MasterAttraction stableID.")
                }

                // Out-of-bounds coordinate check.
                if let bounds = roughParkBounds[parkId],
                   !bounds.contains(latitude: annotation.latitude, longitude: annotation.longitude) {
                    print("⚠️ MapCoordinateService[\(source)]: BAD COORD — \(annotation.id) at (\(annotation.latitude), \(annotation.longitude)) is outside rough \(parkId) bounds.")
                }

                // Duplicate coordinate detection.
                let coordinateKey = String(format: "%.6f,%.6f", annotation.latitude, annotation.longitude)
                coordinateOwners[coordinateKey, default: []].append((id: annotation.id, category: annotation.category))
            }
        }

        // Duplicate ID detection across parks.
        for (id, parks) in ids where parks.count > 1 {
            print("⚠️ MapCoordinateService[\(source)]: DUPLICATE ID — '\(id)' appears in \(parks.joined(separator: ", ")).")
        }

        // Duplicate coordinate (two different pins sharing the same GPS coordinate).
        // Same category at the same coordinate is almost certainly an accidental
        // duplicate (still a warning). Different categories at the same coordinate
        // is treated as a verified co-located facility (e.g. Guest Services'
        // First Aid + Baby Care, or First Aid + Guest Relations) and reported as
        // informational, not a warning — see the coordinateOwners doc comment above.
        for (coordinate, owners) in coordinateOwners where owners.count > 1 {
            let distinctCategories = Set(owners.map(\.category))
            let ownerIDs = owners.map(\.id).joined(separator: " | ")
            if distinctCategories.count > 1 {
                print("ℹ️ MapCoordinateService[\(source)]: CO-LOCATED \(coordinate): \(ownerIDs) (verified shared facility — different categories, not flagged as duplicate).")
            } else {
                print("⚠️ MapCoordinateService[\(source)]: DUPLICATE COORD \(coordinate): \(ownerIDs).")
            }
        }

        // Missing coordinates: map-visible attractions (shouldAppearOnMap == true) with no
        // JSON entry. Only attractions where mapPriority != nil are expected to have a GPS
        // entry — character meets, non-map shows, and unseeded walkthrough/transports with
        // mapPriority == nil are intentionally absent and must NOT generate warnings here.
        let jsonIDs = Set(ids.keys)
        let missing = mapVisibleIDs.subtracting(jsonIDs).sorted()
        if !missing.isEmpty {
            for id in missing {
                print("⚠️ MapCoordinateService[\(source)]: MISSING COORD — '\(id)' has no entry in \(source).")
            }
        } else {
            print("✅ MapCoordinateService[\(source)]: all \(mapVisibleIDs.count) map-visible attractions have coordinates.")
        }

        // Wrong land: JSON land field differs from the park's canonical land list.
        let parkByBackendId: [String: Park] = Dictionary(
            uniqueKeysWithValues: Park.allCases.map { ($0.backendId, $0) }
        )
        for (parkId, annotations) in annotationsByPark {
            guard let park = parkByBackendId[parkId] else { continue }
            let validLands = Set(park.lands)
            for annotation in annotations where !validLands.contains(annotation.land) {
                print("⚠️ MapCoordinateService[\(source)]: WRONG LAND — '\(annotation.rideName)' [\(parkId)] land='\(annotation.land)' not in Park.lands.")
            }
        }

        // ThemeParks.wiki entity ID coverage.
        // Every annotation whose entityId is still nil degrades wait-time matching
        // to name-based heuristics instead of O(1) ID lookup.
        // Populate via: GET https://api.themeparks.wiki/v1/entity/{park.themeparksEntityId}/live
        let allAnnotations  = annotationsByPark.values.flatMap { $0 }
        let withEntityId    = allAnnotations.filter { $0.entityId != nil }
        let missingEntityId = allAnnotations.filter { $0.entityId == nil }
        if missingEntityId.isEmpty {
            print("✅ MapCoordinateService[\(source)]: all \(allAnnotations.count) annotations have ThemeParks entity IDs.")
        } else {
            print("ℹ️ MapCoordinateService[\(source)]: entity ID coverage \(withEntityId.count)/\(allAnnotations.count) — \(missingEntityId.count) missing:")
            // Group by park so the output is easier to action.
            let byPark = Dictionary(grouping: missingEntityId, by: \.parkId)
            for parkId in byPark.keys.sorted() {
                let names = byPark[parkId]!.map(\.rideName).sorted()
                print("  [\(parkId)] — \(names.joined(separator: ", "))")
            }
            print("  → Populate entityId via GET https://api.themeparks.wiki/v1/entity/{park.themeparksEntityId}/live")
        }
    }
}
#endif
