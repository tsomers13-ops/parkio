// MyRideRatings.swift — the guest's own shared ride ratings, ready to list.
//
// Turns the server's `{ rideKey: { overall, updatedAt } }` into rows: newest
// first, each tied back to a local attraction. A key this build does not know
// (a ride added to the website first) is left out rather than shown as a blank.

import Foundation

struct MyRideRatingEntry: Identifiable, Equatable, Sendable {
    /// The rideKey.
    let id: String
    /// The local `Ride.id`, used to open the ride.
    let stableID: String
    let name: String
    let park: String
    let land: String
    let overall: Double
    let date: Date?
}

enum MyRideRatings {

    static func entries(
        from ratings: [String: MyRideRating],
        stableID: (String) -> String? = RideRatingKeys.stableID(forRideKey:),
        attraction: (String) -> MasterAttraction? = { id in RideMasterData.all.first { $0.stableID == id } }
    ) -> [MyRideRatingEntry] {
        ratings.compactMap { rideKey, mine -> MyRideRatingEntry? in
            guard let id = stableID(rideKey), let master = attraction(id) else { return nil }
            return MyRideRatingEntry(
                id: rideKey, stableID: id, name: master.name, park: master.park.rawValue,
                land: master.land, overall: mine.overall, date: mine.updatedDate
            )
        }
        // Newest first; an undated rating sorts last. Ties fall back to the name
        // so the order never shuffles between launches.
        .sorted { lhs, rhs in
            switch (lhs.date, rhs.date) {
            case let (l?, r?) where l != r: return l > r
            case (_?, nil):                 return true
            case (nil, _?):                 return false
            default:                        return lhs.name < rhs.name
            }
        }
    }
}
