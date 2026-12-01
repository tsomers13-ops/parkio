// RideRatingKeys+Lookup.swift — hand-written helpers beside the GENERATED RideRatingKeys.swift.
// (The generated file is overwritten on regeneration, so nothing here lives in it.)

import Foundation

extension RideRatingKeys {

    /// rideKey → stableID, for turning a server response back into a local ride.
    static let stableIDByRideKey: [String: String] = {
        Dictionary(byStableIDPairs: byStableID)
    }()

    static func stableID(forRideKey rideKey: String) -> String? {
        stableIDByRideKey[rideKey]
    }
}

private extension Dictionary where Key == String, Value == String {
    /// Inverts stableID → rideKey. Keys are unique (a test enforces it), so the
    /// last-wins merge never actually discards anything.
    init(byStableIDPairs source: [String: String]) {
        self.init(source.map { ($0.value, $0.key) }, uniquingKeysWith: { _, last in last })
    }
}
