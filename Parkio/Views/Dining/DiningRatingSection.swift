// DiningRatingSection.swift — "Your private notes" List section for the dining detail screen.
//
// Embedded in RideDetailView when attractionType.isDining.
// Ride flows are completely unaffected — this section is never shown for rides,
// shows, character meets, or any non-dining AttractionType.
//
// Phase 2 additions:
//   DiningRecommendationSection — context-aware summary banner rendered as a
//   separate List section ABOVE "Your private notes". Shows:
//     • Rated + favourite  → "One of your favorites · Visited [date]"
//     • Rated ★★★★★        → "Loved this last trip · Visited [date]"
//     • Rated ★★★★☆        → "Really enjoyed this · Visited [date]"
//     • Rated ★★★☆☆        → "Decent, worth a try · Visited [date]"
//     • Rated ★★☆☆☆/★☆☆☆☆ → "Avoid? …" or "Previously rated …" + date
//     • Unrated            → "Haven't tried this yet · Parkio: N/10"
//     • Unrated but Ride.isRidden → "Visited · Last visited [date]"
//       (overridden so this section can never contradict the hero header's
//       "Visited N×", which reads Ride.isRidden directly — see primaryText.
//       Makes no claim about rating status in either system: a Community
//       Rating may exist even though DiningRatingStore has no private one.)
//
// DiningRatingSection (existing) — stars, heart, label, notes, date, edit.
//
// This is the PRIVATE journal: it lives in UserDefaults, feeds
// DiningRecommendationService, and never leaves the device. It is not the
// Community Rating — see Community/CommunityRatingSection.swift, which
// publishes to every Parkio guest. Gate 6 changed the copy here (and only the
// copy) so the two cannot be confused on the same screen.

import SwiftUI

// MARK: - DiningRecommendationSection

/// Read-only List section that surfaces a one-line contextual summary of the
/// user's relationship with a dining venue. Rendered above DiningRatingSection
/// in RideDetailView so the guest sees context before diving into edit controls.
///
/// Read-only — no interactive elements, no sheet presentation.
struct DiningRecommendationSection: View {
    let ride:        Ride
    let accentColor: Color

    @Environment(DiningRatingStore.self) private var ratingStore

    private var currentRating: DiningRating? { ratingStore.rating(for: ride.id) }

    private var recommendation: DiningRecommendation {
        let master = RideMasterData.all.first { $0.stableID == ride.id }
            ?? MasterAttraction(ride.name, park: Park(rawValue: ride.park) ?? .magicKingdom,
                                land: ride.land, type: .quickService, seed: false)
        return DiningRecommendationService.recommend(venue: master, store: ratingStore)
    }

    var body: some View {
        Section {
            HStack(spacing: AppSpacing.md) {
                // ── Icon ────────────────────────────────────────────
                ZStack {
                    Circle()
                        .fill(iconBackgroundColor)
                        .frame(width: 36, height: 36)
                    Image(systemName: recommendation.label.systemImage)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(iconForegroundColor)
                }

                // ── Primary + secondary lines ────────────────────────
                VStack(alignment: .leading, spacing: 2) {
                    Text(primaryText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(
                            recommendation.label.isPositive
                                ? AppColor.textPrimary
                                : AppColor.textSecondary
                        )

                    Text(secondaryLine)
                        .font(.caption)
                        .foregroundStyle(AppColor.textTertiary)
                }

                Spacer()
            }
            .padding(.vertical, AppSpacing.xs)
        }
        .listRowBackground(AppColor.card)
    }

    // MARK: - Helpers

    /// `recommendation.label` means "has this been RATED", not "has this been
    /// VISITED" — those can disagree (e.g. a ride-log visit with no private
    /// rating yet). Ride.isRidden is the single authoritative visited fact
    /// shared with the hero header above, so this reconciles the label's own
    /// copy only for the specific case where they'd otherwise contradict it.
    private var primaryText: String {
        recommendation.label.displayString(reconciledWithRideVisited: ride.isRidden)
    }

    private var secondaryLine: String {
        if let r = currentRating, let visited = r.lastVisited {
            let formatted = visited.formatted(date: .abbreviated, time: .omitted)
            return "Last visited \(formatted)"
        }
        // No private rating, but the venue has been visited some other way
        // (e.g. the "Log a visit" date picker) — still a visit, not nothing.
        if ride.isRidden, let visited = ride.mostRecentDate {
            let formatted = visited.formatted(date: .abbreviated, time: .omitted)
            return "Last visited \(formatted)"
        }
        // Unvisited — show Parkio score as context
        if let score = RideMasterData.diningByStableID[ride.id]?.parkioScore {
            return "Parkio rates this \(score) / 10"
        }
        return "No visit recorded yet"
    }

    private var iconBackgroundColor: Color {
        switch recommendation.label {
        case .markedFavorite:              return AppColor.error.opacity(0.12)
        case .lovedLastTrip, .highlyRated: return accentColor.opacity(0.12)
        case .wouldAvoid:                  return AppColor.brandGoldDeep.opacity(0.12)
        default:                           return AppColor.skeleton.opacity(0.5)
        }
    }

    private var iconForegroundColor: Color {
        switch recommendation.label {
        case .markedFavorite:              return AppColor.error
        case .lovedLastTrip, .highlyRated: return accentColor
        case .wouldAvoid:                  return AppColor.brandGoldDeep
        default:                           return AppColor.textTertiary
        }
    }
}

// MARK: - DiningRatingSection

struct DiningRatingSection: View {
    let ride: Ride
    let accentColor: Color

    @Environment(DiningRatingStore.self) private var ratingStore
    @State private var showSheet = false

    /// Current rating, re-evaluated each time ratingStore.ratings changes.
    private var currentRating: DiningRating? {
        ratingStore.rating(for: ride.id)
    }

    // MARK: - Body

    var body: some View {
        Section("Your private notes") {
            content
        }
        .listRowBackground(AppColor.card)
        .sheet(isPresented: $showSheet) {
            DiningRatingSheet(
                ride:        ride,
                existing:    currentRating,
                accentColor: accentColor
            )
        }
    }

    // MARK: - Content router

    @ViewBuilder
    private var content: some View {
        if let existing = currentRating {
            ratedView(existing)
        } else {
            unratedView
        }
    }

    // MARK: - Rating label helper

    private func ratingLabel(for stars: Double) -> String {
        switch stars {
        case 5...:   return "Loved it"
        case 4..<5:  return "Great"
        case 3..<4:  return "Good"
        case 2..<3:  return "Just OK"
        default:     return "Wouldn't Return"
        }
    }

    // MARK: - Rated state

    @ViewBuilder
    private func ratedView(_ rating: DiningRating) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {

            // Stars + favourite icon
            HStack(alignment: .center) {
                StarRatingView(
                    rating:      .constant(rating.rating),
                    starFont:    .title3,
                    activeColor: accentColor,
                    interactive: false
                )

                Spacer()

                if rating.isFavorite {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(AppColor.error)
                        .accessibilityLabel("Marked as favourite")
                }
            }

            // Descriptive label beneath the stars
            Text(ratingLabel(for: rating.rating))
                .font(.caption)
                .foregroundStyle(AppColor.textSecondary)

            // Notes
            if !rating.notes.isEmpty {
                Text(rating.notes)
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Last visited
            if let lastVisited = rating.lastVisited {
                Label(
                    "Visited \(lastVisited.formatted(date: .abbreviated, time: .omitted))",
                    systemImage: "calendar"
                )
                .font(.caption)
                .foregroundStyle(AppColor.textTertiary)
            }

            // Edit button
            Button {
                AppHaptic.light()
                showSheet = true
            } label: {
                Text("Edit private note")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accentColor)
            }
            .buttonStyle(.plain)

            privateCaption
        }
        .padding(.vertical, AppSpacing.xs)
    }

    // MARK: - Unrated state

    private var unratedView: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text("You haven't added a private note for this location yet.")
                .font(.subheadline)
                .foregroundStyle(AppColor.textSecondary)

            Button("Add a private note") {
                AppHaptic.light()
                showSheet = true
            }
            .buttonStyle(.borderedProminent)
            .tint(accentColor)

            privateCaption
        }
        .padding(.vertical, AppSpacing.xs)
    }

    // MARK: - Privacy caption

    /// Shown in both states, so the promise is next to the control that relies
    /// on it rather than only on the empty screen.
    private var privateCaption: some View {
        Text("Only you can see this. It never leaves your device.")
            .font(.caption2)
            .foregroundStyle(AppColor.textTertiary)
    }
}
