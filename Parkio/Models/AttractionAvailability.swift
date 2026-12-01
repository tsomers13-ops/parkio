// AttractionAvailability.swift — Which section of the attractions list a ride belongs in.
//
// Pure placement rules, kept out of the view so they can be tested directly.
//
// A ride moves out of the main list only when live data says so AND that data
// can be trusted. If the live feed is missing, failed, or older than the
// staleness threshold, every ride stays in the main list — a failed fetch must
// never hide anything. Placement is recomputed from the latest live state on
// every render, so a ride returns to the main list on the next 180-second
// refresh once its status is OPERATING. Nothing is stored.

import Foundation

enum AttractionAvailabilityGroup: Equatable {
    /// The main list — operating, closed for the day, unknown, or no trusted data.
    case available
    /// Live status DOWN.
    case temporarilyDown
    /// Live status REFURBISHMENT.
    case refurbishment
}

enum AttractionAvailability {

    /// A section with more than this many rides is collapsed to its header.
    static let collapseThreshold = 5

    /// Live data older than this is not trusted to hide a ride. Matches
    /// `WaitTimeViewModel.stalenessThresholdSeconds`.
    static let staleAfter: TimeInterval = 600

    static func isCollapsible(count: Int) -> Bool {
        count > collapseThreshold
    }

    static func group(
        for state: LiveRideState?,
        now: Date = Date(),
        staleAfter: TimeInterval = AttractionAvailability.staleAfter
    ) -> AttractionAvailabilityGroup {
        guard let state else { return .available }
        guard !state.isStale, now.timeIntervalSince(state.fetchedAt) <= staleAfter else {
            return .available
        }
        switch state.status {
        case .down:          return .temporarilyDown
        case .refurbishment: return .refurbishment
        default:             return .available   // operating, closed, unknown
        }
    }
}
