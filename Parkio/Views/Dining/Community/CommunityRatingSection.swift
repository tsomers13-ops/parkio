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
// The same views serve a festival food or drink item: `target` says whether
// the subject is a restaurant or a festival item, and `style` whether it sits in
// a List (restaurants) or in a card on a ScrollView screen (festival items).
//
// Every rating is public and there is one per thing: "My Rating" (tap the
// stars, pick a value, it's saved) and "All Ratings" (the community average),
// in CommunityRatingRows.swift. Taste, Value and Quality are optional detail
// behind a link to the form.
//
// Renders nothing at all for the 24 venues with no venueKey. The public read
// only fills All Ratings: a slow or failed read must not hide My Rating, and a
// service that is down is never described as "no ratings."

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
    /// Present on the restaurant screen; the festival item screen has none.
    @Environment(DiningRatingStore.self) private var diningRatingStore: DiningRatingStore?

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

    /// A festival food or drink item. `prefillOverall` supplies the guest's own
    /// private rating, so the form starts with it the first time they rate.
    init(festivalItemID: String, festivalID: String, itemName: String, accentColor: Color,
         prefillOverall: (() -> Double?)? = nil) {
        self.target = .festivalItem(festivalItemID, festivalID: festivalID)
        self.venueName = itemName
        self.accentColor = accentColor
        self.ride = nil
        self.style = .card
        self.formFooter = "Your rating helps other Parkio guests decide what to try."
        let model = CommunityRatingViewModel(target: target, service: CommunityRatingService.shared)
        model.prefillOverall = prefillOverall
        _model = State(wrappedValue: model)
    }

    var body: some View {
        Group {
            switch model.load {
            case .unavailable where target.isRide:
                // The route is down or not deployed. Say so and offer nothing
                // else: no stars, no zero, no control that cannot work.
                container {
                    Text("Ratings aren't available right now.")
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                        .accessibilityIdentifier("parkio.ride.rating.unavailable")
                }

            default:
                // One public rating: "My Rating" (tap to pick a value) and
                // "All Ratings" (the community average). A failed or slow public
                // read never hides the guest's own control.
                container {
                    VStack(alignment: .leading, spacing: AppSpacing.md) {
                        CommunityRatingRows(model: model, accentColor: accentColor)

                        if !target.isRide {
                            dimensionRows
                            detailsLink
                        }

                        sharedCaption
                    }
                    .padding(.vertical, AppSpacing.xs)
                }
            }
        }
        .task {
            // The one approved cross-system effect: a successful Community
            // Rating implies a local visit. logVisitIfNeeded is idempotent,
            // so re-assigning this on every task re-run is harmless.
            if let ride { model.onSubmitSucceeded = { ride.logVisitIfNeeded(in: context) } }
            // Restaurants: keep the stored rating in step with the public one,
            // so recommendations and sorting keep working offline.
            if let ride, let store = diningRatingStore {
                let attractionID = ride.id
                model.onMyRatingChanged = { overall in
                    guard let overall else { return }
                    store.recordSharedRating(overall, for: attractionID, lastVisited: ride.mostRecentDate)
                }
            }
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

    // MARK: - Taste, Value and Quality

    /// Only dimensions somebody answered, each with its own denominator.
    private var dimensionRows: some View {
        ForEach(model.visibleDimensions, id: \.name) { row in
            AdaptiveStack(stackedSpacing: AppSpacing.xxs) {
                Text(row.name)
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
                AdaptiveSpacer()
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
    }

    private var hasDetails: Bool {
        guard let mine = model.myRating else { return false }
        return mine.taste != nil || mine.value != nil || mine.quality != nil
    }

    /// Optional detail for guests who want it. Overall in the form is the same
    /// rating as My Rating.
    private var detailsLink: some View {
        Button {
            AppHaptic.light()
            model.openForm()
            isPresentingForm = true
        } label: {
            Text(hasDetails ? "Change Taste, Value and Quality" : "Add Taste, Value and Quality")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accentColor)
                .multilineTextAlignment(.leading)
                .minimumTapArea()
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("parkio.rating.details")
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
}
