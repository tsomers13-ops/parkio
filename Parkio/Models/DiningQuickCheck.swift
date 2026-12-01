// DiningQuickCheck.swift — one-tap "I've been here" for dining venues.
//
// A quick check logs a dated visit with no food/drink choice, which the app
// shows as "Not specified". The detailed "Log a visit" flow on the detail
// screen is separate and keeps its food/drink choice.
//
// What counts as a quick check: a visit dated today, with no consumption and no
// My Day origin. That is also the exact shape of the visit that rating a venue
// logs (Ride.logVisitIfNeeded), which is the point — checking a venue and rating
// it the same day is one visit, not two. Unchecking removes only that visit and
// never touches an older visit or a detailed one.

import Foundation
import SwiftData

enum DiningQuickCheck {

    /// Today's quick-check visits for this venue.
    static func todaysQuickChecks(
        for ride: Ride,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [RideLog] {
        ride.logs.filter {
            $0.diningConsumptionRawValue == nil
                && $0.myDayItemId == nil
                && calendar.isDate($0.date, inSameDayAs: now)
        }
    }

    static func isChecked(_ ride: Ride, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        !todaysQuickChecks(for: ride, now: now, calendar: calendar).isEmpty
    }

    /// Logs a visit for today unless today's quick check already exists.
    /// Returns true when a visit was added.
    @discardableResult
    static func check(
        _ ride: Ride,
        in context: ModelContext,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        guard !isChecked(ride, now: now, calendar: calendar) else { return false }
        let log = RideLog(date: now, ride: ride)
        context.insert(log)
        ride.logs.append(log)
        try? context.save()
        return true
    }

    /// Removes only today's quick-check visit(s). Returns how many were removed.
    @discardableResult
    static func uncheck(
        _ ride: Ride,
        in context: ModelContext,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        let targets = todaysQuickChecks(for: ride, now: now, calendar: calendar)
        for log in targets {
            context.delete(log)
            if let i = ride.logs.firstIndex(where: { $0.persistentModelID == log.persistentModelID }) {
                ride.logs.remove(at: i)
            }
        }
        if !targets.isEmpty { try? context.save() }
        return targets.count
    }

    /// The tap: uncheck when today's quick check exists, otherwise check.
    /// Returns true when the venue is now checked for today.
    @discardableResult
    static func toggle(
        _ ride: Ride,
        in context: ModelContext,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        if isChecked(ride, now: now, calendar: calendar) {
            uncheck(ride, in: context, now: now, calendar: calendar)
            return false
        }
        check(ride, in: context, now: now, calendar: calendar)
        return true
    }
}
