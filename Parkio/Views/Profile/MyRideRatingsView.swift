// MyRideRatingsView.swift — "My ride ratings": every ride this guest rated for the
// Parkio community, newest first. Reached from the Profile tab.
//
// Read from the server (the ratings are shared, not a local journal), and only if
// this device has an identity — asking never creates one. If the route is down or
// not deployed yet it says so, and shows nothing else.

import SwiftUI
import SwiftData

struct MyRideRatingsView: View {

    private enum Phase {
        case loading
        case loaded([MyRideRatingEntry])
        case unavailable
    }

    @Query private var allRides: [Ride]
    @State private var phase: Phase = .loading
    @State private var selectedRide: Ride?

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()
            switch phase {
            case .loading:
                ProgressView()
            case .unavailable:
                message("Ratings aren't available right now.", id: "parkio.myRideRatings.unavailable")
            case .loaded(let entries) where entries.isEmpty:
                message("You haven't rated any rides yet.", id: "parkio.myRideRatings.empty")
            case .loaded(let entries):
                List(entries) { entry in
                    Button { open(entry) } label: { row(entry) }
                        .buttonStyle(.plain)
                        .listRowBackground(AppColor.card)
                        .accessibilityIdentifier("parkio.myRideRatings.row")
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("My ride ratings")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $selectedRide) { ride in
            RideDetailView(ride: ride)
        }
    }

    private func message(_ text: String, id: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(AppColor.textSecondary)
            .multilineTextAlignment(.center)
            .padding(AppSpacing.xl)
            .accessibilityIdentifier(id)
    }

    private func row(_ entry: MyRideRatingEntry) -> some View {
        HStack(spacing: AppSpacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(VenueDisplayName.text(entry.name, id: entry.stableID))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)
                Text("\(entry.park) · \(entry.land)")
                    .font(.caption)
                    .foregroundStyle(AppColor.textTertiary)
                if let date = entry.date {
                    Text(Self.dateFormatter.string(from: date))
                        .font(.caption)
                        .foregroundStyle(AppColor.textTertiary)
                }
            }
            Spacer(minLength: AppSpacing.sm)
            HStack(spacing: AppSpacing.xxs) {
                Text(RatingText.stars(entry.overall))
                    .font(.headline)
                    .foregroundStyle(AppColor.textPrimary)
                Image(systemName: "star.fill")
                    .font(.caption)
                    .foregroundStyle(AppColor.brandGold)
                    .accessibilityHidden(true)
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColor.textTertiary)
        }
        .padding(.vertical, AppSpacing.xs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(entry.name), \(RatingText.stars(entry.overall)) out of 5"
            + (entry.date.map { ", rated \(Self.dateFormatter.string(from: $0))" } ?? "")
        )
        .accessibilityAddTraits(.isButton)
    }

    private func open(_ entry: MyRideRatingEntry) {
        selectedRide = allRides.first { $0.id == entry.stableID }
    }

    private func load() async {
        do {
            let mine = try await CommunityRatingService.shared.myRideRatings()
            phase = .loaded(MyRideRatings.entries(from: mine))
        } catch {
            phase = .unavailable
        }
    }
}
