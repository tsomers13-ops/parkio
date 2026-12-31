// PlanDay.swift — a day the guest is planning ahead of time in My Day, and the pure
// date helpers behind it.
//
// A day is stored as a plain calendar date ("2027-01-06"), never as a moment in time:
// "January 6 at Disneyland" is the same day whether the plan is made in Florida or in
// California. Times inside a planned day are clock times at the park (see
// `PlanDates.sameClockTime`), so 9:30 AM planned at home still reads 9:30 AM there.

import Foundation

/// One planned day. At most one per date.
struct PlanDay: Codable, Equatable, Hashable, Identifiable {
    /// "yyyy-MM-dd".
    var key: String
    /// Backend id of the day's main park. Items can still come from another park.
    var parkId: String

    var id: String { key }
    var park: Park { Park.fromBackendId(parkId) ?? .magicKingdom }

    /// "Wed, Jan 6"
    var shortLabel: String { PlanDates.label(key, template: "EEEMMMd") }
    /// "Wednesday, January 6"
    var longLabel: String { PlanDates.label(key, template: "EEEEMMMMd") }
}

enum PlanDates {

    private static func gregorian(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    /// The calendar date of `date` as "yyyy-MM-dd", on the phone's clock by default.
    static func key(for date: Date, in zone: TimeZone = .current) -> String {
        let parts = gregorian(zone).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The moment it is `hour`:`minute` on that date in `zone`; nil for an unreadable key.
    static func date(_ key: String, hour: Int, minute: Int = 0, in zone: TimeZone = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return gregorian(zone).date(from: DateComponents(
            year: parts[0], month: parts[1], day: parts[2], hour: hour, minute: minute
        ))
    }

    /// The same clock time ("9:30 AM") on another day and in another time zone.
    static func sameClockTime(as time: Date, from: TimeZone, on key: String, in zone: TimeZone) -> Date? {
        let parts = gregorian(from).dateComponents([.hour, .minute], from: time)
        return date(key, hour: parts.hour ?? 0, minute: parts.minute ?? 0, in: zone)
    }

    /// The date written the way the phone's language writes it.
    static func label(_ key: String, template: String) -> String {
        guard let noon = date(key, hour: 12) else { return key }
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: noon)
    }
}

// MARK: - PlanTarget

/// Something in the app that can be put on My Day: a ride, show, character, restaurant or shop.
struct PlanTarget: Equatable {
    /// The master-data stableID (which is also `Ride.id` and the map pin's id).
    let stableID: String
    let name: String
    let land: String?
    let parkId: String?
    let type: MyDayItemType

    var park: Park? { parkId.flatMap(Park.fromBackendId) }

    init(stableID: String, name: String, land: String?, parkId: String?, type: MyDayItemType? = nil) {
        self.stableID = stableID
        self.name = name
        self.land = (land?.isEmpty ?? true) ? nil : land
        self.parkId = parkId
        self.type = type ?? MyDayItemType.forAttraction(stableID)
    }

    init(ride: Ride) {
        self.init(stableID: ride.id, name: ride.name, land: ride.land,
                  parkId: Park(rawValue: ride.park)?.backendId)
    }

    init(shop: MasterShop) {
        self.init(stableID: shop.stableID, name: shop.name, land: shop.land,
                  parkId: shop.parkId, type: .shopping)
    }
}

extension MyDayItemType {
    /// What an attraction is on My Day. A restaurant is food, not a ride.
    static func forAttraction(_ stableID: String) -> MyDayItemType {
        guard let type = RideMasterData.typeByStableID[stableID] else { return .ride }
        switch type {
        case .show, .walkthrough:          return .show
        case .characterMeet:               return .character
        case .ride, .transport, .future:   return .ride
        case .quickService, .snackStand, .tableService, .lounge, .festivalBooth:
            return .food
        }
    }
}
