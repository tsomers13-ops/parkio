// CommunityRatingSection.swift — "Parkio Community" on the dining detail screen.
//
// One of three distinct things a venue can carry, and the labels do the work of
// keeping them apart:
//
//   Parkio Community  — what other Parkio guests collectively rated, out of 5
//   Parkio editorial  — Parkio's own assessment, out of 10, in the banner below
//   Your private notes— the guest's own journal, which never leaves the device
//
// Header is "Parkio Community" rather than "Guest Rating" on purpose: in a park
// app the user IS a guest, so "Guest Rating" reads as "my rating" — precisely
// the private feature sitting further down the same screen.
//
// The same views serve a Festival of the Holidays item: `target` says whether
// the subject is a restaurant or a festival item, and `style` whether it sits in
// a List (restaurants) or in a card on a ScrollView screen (festival items).
//
// Renders nothing at all for the 24 venues with no venueKey. An eligible
// venue always offers the rate button. The public read only fills the
// summary: a slow or failed read must not hide the button, and a service
// that is down is never described as "no ratings."

import SwiftUI
import SwiftData

struct CommunityRatingSection: View {

    /// A List `Section` (restaurant detail) or a self-contained card (festival item).
    enum Style { case listSection, card }

    let target: RatingTarget
    /// The restaurant or item name, for "Be the first to rate …".
    let venueName: String
    let accentColor: Color
    /// Restaurants only: a successful rating implies a local visit.
    let ride: Ride?
    var style: Style = .listSection
    /// Shown above the stars in the rating form.
    var formFooter: String = "Your rating helps other Parkio guests decide where to eat."

    @Environment(\.modelContext) private var context

    @State private var model: CommunityRatingViewModel

    /// Drives the push onto RideDetailView's NavigationStack.
    ///
    /// Stored, not derived from `model.form`: a `Binding(get:set:)` rebuilt in
    /// `body` hands SwiftUI a new object each evaluation, and it writes `false`
    /// into the one it retires — which a `set` closure cannot tell apart from a
    /// real dismissal.
    @State private var isPresentingForm = false

    /// A restaurant.
    init(venueKey: String, venueName: String, accentColor: Color, ride: Ride) {
        self.target = .venue(venueKey)
        self.venueName = venueName
        self.accentColor = accentColor
        self.ride = ride
        _model = State(wrappedValue: CommunityRatingViewModel(
            target: .venue(venueKey),
            service: CommunityRatingService()
        ))
    }

    /// A ride: shared Overall rating, half stars, no Taste, Value or Quality.
    init(rideKey: String, rideName: String, accentColor: Color) {
        self.target = .ride(rideKey)
        self.venueName = rideName
        self.accentColor = accentColor
        self.ride = nil
        self.formFooter = "Your rating helps other Parkio guests decide what to ride."
        _model = State(wrappedValue: CommunityRatingViewModel(
            target: .ride(rideKey),
            service: CommunityRatingService.shared
        ))
    }

    /// A Festival of the Holidays item. `prefillOverall` supplies the guest's own
    /// private rating, so the form starts with it the first time they rate.
    init(festivalItemID: String, itemName: String, accentColor: Color,
         prefillOverall: (() -> Double?)? = nil) {
        self.target = .festivalItem(festivalItemID)
        self.venueName = itemName
        self.accentColor = accentColor
        self.ride = nil
        self.style = .card
        self.formFooter = "Your rating helps other Parkio guests decide what to try."
        let model = CommunityRatingViewModel(target: .festivalItem(festivalItemID), service: CommunityRatingService.shared)
        model.prefillOverall = prefillOverall
        _model = State(wrappedValue: model)
    }

    var body: some View {
        Group {
            switch model.load {
            case .unavailable where target.isRide:
                // The route is down or not deployed. Say so and offer nothing
                // else: no stars, no zero, no button that cannot work.
                container {
                    Text("Ratings aren't available right now.")
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                        .accessibilityIdentifier("parkio.ride.rating.unavailable")
                }

            case .unavailable:
                // The public read failed. Keep the rate action; do not claim
                // the restaurant has no ratings.
                container {
                    Text("Guest ratings aren't available right now.")
                        .font(.caption)
                        .foregroundStyle(AppColor.textTertiary)
                    rateButton
                    sharedCaption
                }

            case .idle, .loading:
                container {
                    HStack(spacing: AppSpacing.sm) {
                        ProgressView().scaleEffect(0.7).tint(AppColor.textTertiary)
                        Text("Loading guest ratings…")
                            .font(.caption)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                    rateButton
                    .padding(.vertical, AppSpacing.xs)
                }

            case .zero:
                container { zeroState }

            case .rated(let aggregate):
                container { ratedState(aggregate) }
            }
        }
        .task {
            // The one approved cross-system effect: a successful Community
            // Rating implies a local visit. logVisitIfNeeded is idempotent,
            // so re-assigning this on every task re-run is harmless.
            if let ride { model.onSubmitSucceeded = { ride.logVisitIfNeeded(in: context) } }
            model.loadIfNeeded()
        }
        // Pushed onto the stack RideDetailView already owns — never presented
        // as a second sheet over the dining detail sheet. See the note at the
        // top of CommunityRatingForm.swift for why.
        .navigationDestination(isPresented: $isPresentingForm) {
            CommunityRatingForm(model: model, venueName: venueName, accentColor: accentColor,
                                footer: formFooter, identifierPrefix: identifierPrefix,
                                showsDimensions: !target.isRide)
        }
        // Read aloud as it appears, since it is not tied to anything the guest touched.
        .onChange(of: model.confirmation) { _, new in
            if let new { AccessibilityNotification.Announcement(new.text).post() }
        }
    }

    private var identifierPrefix: String? {
        switch target {
        case .festivalItem: return "parkio.festival.community."
        case .ride:         return "parkio.ride.community."
        case .venue:        return nil
        }
    }

    /// "Parkio Community" as a List section or as a card.
    @ViewBuilder
    private func container<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        switch style {
        case .listSection:
            Section(target.isRide ? "Rating" : "Parkio Community") { content() }
                .listRowBackground(AppColor.card)
        case .card:
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text("Parkio Community")
                    .font(.headline)
                    .foregroundStyle(AppColor.textPrimary)
                content()
            }
            .padding(AppSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("parkio.festival.community.card")
        }
    }

    // MARK: - Zero

    private var zeroState: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            // Never "0.0" and never empty stars pretending to be a score.
            Text("No guest ratings yet")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColor.textPrimary)
            Text("Be the first to rate \(venueName).")
                .font(.caption)
                .foregroundStyle(AppColor.textSecondary)

            confirmationNote
            rateButton
            sharedCaption
        }
        .padding(.vertical, AppSpacing.xs)
    }

    // MARK: - Rated

    @ViewBuilder
    private func ratedState(_ aggregate: CommunityRatingAggregate) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {

            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                Text(averageText(aggregate.overallAverage))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)
                Image(systemName: "star.fill")
                    .font(.subheadline)
                    .foregroundStyle(AppColor.brandGold)
                    .accessibilityHidden(true)
                Text(countText(aggregate.ratingCount))
                    .font(.caption)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "Parkio Community rating, \(averageText(aggregate.overallAverage)) out of 5, "
                + "from \(countText(aggregate.ratingCount))"
            )

            // Only dimensions somebody answered, each with its own denominator.
            ForEach(model.visibleDimensions, id: \.name) { row in
                HStack {
                    Text(row.name)
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                    Spacer()
                    Text(averageText(row.average))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                    Text("(\(countText(row.count)))")
                        .font(.caption2)
                        .foregroundStyle(AppColor.textTertiary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(
                    "\(row.name), \(averageText(row.average)) out of 5, from \(countText(row.count))"
                )
            }

            if let mine = model.myRating {
                Divider()
                Text("Your community rating")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColor.textSecondary)
                Text(personalSummary(mine))
                    .font(.caption)
                    .foregroundStyle(AppColor.textTertiary)
            }

            confirmationNote

            rateButton
            sharedCaption
        }
        .padding(.vertical, AppSpacing.xs)
    }

    // MARK: - Shared pieces

    /// "Thanks, your rating is saved." / "Rating updated." — driven by the model's
    /// own `confirmation`, which outlives the form that set it.
    @ViewBuilder
    private var confirmationNote: some View {
        if let confirmation = model.confirmation {
            Text(confirmation.text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(accentColor)
                .accessibilityIdentifier("parkio.community.confirmation")
        }
    }

    private var rateButton: some View {
        Button {
            AppHaptic.light()
            model.openForm()
            isPresentingForm = true
        } label: {
            Text(model.hasPersonalRating ? "Update rating" : "Rate for other guests")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accentColor)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("parkio.community.rateCTA")
    }

    private var sharedCaption: some View {
        Text("Shared with everyone using Parkio.")
            .font(.caption2)
            .foregroundStyle(AppColor.textTertiary)
    }

    // MARK: - Formatting

    private func averageText(_ average: Double?) -> String {
        guard let average else { return "—" }
        return String(format: "%.1f", average)
    }

    /// "1 rating" / "2 ratings" — never "1 ratings".
    private func countText(_ count: Int) -> String {
        "\(count) \(count == 1 ? "rating" : "ratings")"
    }

    private func personalSummary(_ rating: PersonalDiningRating) -> String {
        var parts = ["Overall \(RatingText.stars(rating.overall))/5"]
        if let taste = rating.taste { parts.append("Taste \(RatingText.stars(taste))") }
        if let value = rating.value { parts.append("Value \(RatingText.stars(value))") }
        if let quality = rating.quality { parts.append("Quality \(RatingText.stars(quality))") }
        return parts.joined(separator: " · ")
    }
}
