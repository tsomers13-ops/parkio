// MyDayRideLog.swift — the one place where a My Day item and a ride's log meet.
//
// One ride, one visit, wherever it is logged:
//   • from its My Day row  — adds a visit, unless one was logged elsewhere since the ride
//                            was put on the list
//   • from the map         — adds the visit and marks today's My Day item done
//   • undone in My Day     — removes the visit that belongs to the item
//
// A visit belongs to an item through RideLog.myDayItemId.

import Foundation
import SwiftData

@MainActor
enum MyDayRideLog {

    // MARK: My Day row

    /// Marks the item done, or undoes that. A ride also gets, or loses, its visit.
    static func toggle(_ item: MyDayItem, ride: Ride?, store: MyDayStore, context: ModelContext, now: Date = Date()) {
        store.toggle(item)
        guard item.type == .ride else { return }
        if item.isChecked {
            removeVisits(of: item, context: context)
        } else if let ride, visit(for: item, ride: ride, now: now) == nil {
            // Checked off after its day is over: the visit belongs to that day.
            let log = RideLog(date: item.visitDate(now: now), ride: ride, myDayItemId: item.id.uuidString)
            context.insert(log)
            ride.logs.append(log)
            try? context.save()
            recordParkVisit(log, ride: ride, context: context)
        }
    }

    /// Deletes the item, and the visit that came with it.
    static func delete(_ item: MyDayItem, store: MyDayStore, context: ModelContext) {
        if item.type == .ride { removeVisits(of: item, context: context) }
        store.remove(item)
    }

    /// The visit this item stands for: its own, or one logged elsewhere in the app on the
    /// same park day since the item was added. A visit from before that is an earlier ride,
    /// and one that belongs to another item is that item's.
    static func visit(for item: MyDayItem, ride: Ride, now: Date = Date()) -> RideLog? {
        let key = item.id.uuidString
        if let own = ride.logs.first(where: { $0.myDayItemId == key }) { return own }
        guard let park = Park(rawValue: ride.park) else { return nil }
        let day = ParkVisitService.parkLocalDay(for: item.visitDate(now: now), park: park)
        return ride.logs.first {
            $0.myDayItemId == nil && $0.date >= item.addedAt
                && ParkVisitService.parkLocalDay(for: $0.date, park: park) == day
        }
    }

    // MARK: Map

    /// Logs a ride from the map and marks today's My Day item for it done. Logging again
    /// after that is another ride. Throws, with nothing changed, when it can't be saved.
    static func logFromMap(_ ride: Ride, store: MyDayStore, context: ModelContext, now: Date = Date()) throws {
        let item = store.items.first { $0.type == .ride && !$0.isChecked && $0.rideId == ride.id }
        let log = RideLog(date: now, myDayItemId: item?.id.uuidString)
        ride.logs.append(log)
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        if let item {
            store.toggle(item)
            recordParkVisit(log, ride: ride, context: context)
        }
    }

    static func isLoggedToday(_ ride: Ride, now: Date = Date()) -> Bool {
        guard let park = Park(rawValue: ride.park) else { return false }
        let today = ParkVisitService.parkLocalDay(for: now, park: park)
        return ride.logs.contains { ParkVisitService.parkLocalDay(for: $0.date, park: park) == today }
    }

    // MARK: Helpers

    private static func recordParkVisit(_ log: RideLog, ride: Ride, context: ModelContext) {
        guard let park = Park(rawValue: ride.park) else { return }
        ParkVisitService.upsertParkVisit(for: park, rideDate: log.date, context: context)
    }

    /// Removes the item's own visits, and the park day when nothing else was logged on it.
    /// The filter runs in memory: #Predicate has trouble with optional strings on iOS 17.
    private static func removeVisits(of item: MyDayItem, context: ModelContext) {
        let key = item.id.uuidString
        let logs = ((try? context.fetch(FetchDescriptor<RideLog>())) ?? []).filter { $0.myDayItemId == key }
        guard !logs.isEmpty else { return }
        // Read before deleting; the park-day check needs the store without them.
        let days: [(park: Park, date: Date)] = logs.compactMap { log in
            guard let ride = log.ride, let park = Park(rawValue: ride.park) else { return nil }
            return (park: park, date: log.date)
        }
        for log in logs {
            log.ride?.logs.removeAll { $0.persistentModelID == log.persistentModelID }
            context.delete(log)
        }
        try? context.save()
        for day in days {
            ParkVisitService.cleanupParkVisitIfNeeded(for: day.park, rideDate: day.date, context: context)
        }
    }
}
