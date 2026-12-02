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

    /// The My Day item for this show at this time. `land` and `rideId` come from the
    /// matching attraction (so "Show on Map" works) and stay nil when there is none.
    static func item(for entry: LiveShowEntry, at time: Date, park: Park) -> MyDayItem {
        let match = attraction(named: entry.name, in: park)
        var item = MyDayItem(
            title: entry.name,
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
