// ShowtimeMyDay.swift — turns a "Showtimes today" entry and one of its times into a My Day item.

import Foundation

enum ShowtimeMyDay {

    /// "showtime:<park.rawValue>:<entry id>:<time as ISO 8601>"
    static func key(park: Park, entryID: String, time: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return "showtime:\(park.rawValue):\(entryID):\(formatter.string(from: time))"
    }

    /// The park's attraction whose name or alias is this show's name (punctuation, case
    /// and a leading "The" ignored), or nil. Dining is never matched.
    static func attraction(named name: String, in park: Park) -> MasterAttraction? {
        let wanted = LightningLaneTable.normalize(name)
        return RideMasterData.all.first { a in
            a.park == park && !a.type.isDining
                && ([a.name] + a.aliases).map(LightningLaneTable.normalize).contains(wanted)
        }
    }

    // MARK: Titles

    /// Normalised land and area names of a park (same normaliser as the attraction lookup).
    private static func placeKeys(for park: Park) -> Set<String> {
        var names = Set(park.lands)
        for a in RideMasterData.all where a.park == park { names.insert(a.land) }
        return Set(names.map(LightningLaneTable.normalize))
    }

    /// "Main Street Philharmonic at Main Street, U.S.A." → "Main Street Philharmonic".
    /// Only a trailing " at <place>" whose place is a land or area of this park is dropped;
    /// any other " at " stays ("Mickey at Town Square Theater" keeps its name).
    static func cleanTitle(_ name: String, park: Park) -> String {
        guard let range = name.range(of: " at ", options: .backwards) else { return name }
        let base  = String(name[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
        let place = String(name[range.upperBound...])
        guard !base.isEmpty, placeKeys(for: park).contains(LightningLaneTable.normalize(place)) else { return name }
        return base
    }

    /// The park a My Day item belongs to, from its backend id.
    static func park(forBackendID id: String?) -> Park? {
        guard let id else { return nil }
        return Park.allCases.first { $0.backendId == id }
    }

    /// The My Day item for this show at this time. `land` and `rideId` come from the
    /// matching attraction (so "Show on Map" works) and stay nil when there is none.
    static func item(for entry: LiveShowEntry, at time: Date, park: Park) -> MyDayItem {
        let name  = cleanTitle(entry.name, park: park)
        let match = attraction(named: name, in: park)
        var item = MyDayItem(
            title: name,
            type: entry.isMeet ? .character : .show,
            land: match?.land,
            parkId: park.backendId
        )
        item.rideId = match?.stableID
        item.scheduledTime = time
        item.showtimeKey = key(park: park, entryID: entry.id, time: time)
        return item
    }
}
