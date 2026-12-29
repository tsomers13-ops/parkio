// ProfileView.swift — Profile & settings tab (Phase 2 design system)

import SwiftUI
import SwiftData

// File-level so ParkProgressRow (a separate struct) can reference it.
fileprivate struct ParkStat: Identifiable {
    let park: Park
    let ridden: Int
    let total: Int
    var id: String { park.id }
    var completion: Double { total > 0 ? Double(ridden) / Double(total) : 0 }
}

struct ProfileView: View {
    @Query private var seededEntities: [Ride]
    @Query private var allLogs: [RideLog]

    /// Rides only. The Ride store also holds dining venues, shows, character
    /// meets and shops, which must not count toward "rides to go".
    private var allRides: [Ride] {
        seededEntities.filter { RideMasterData.typeByStableID[$0.id] == .ride }
    }

    @State private var showResetAlert = false
    @Environment(\.modelContext) private var modelContext
    @Environment(AppAppearanceManager.self) private var appearanceManager
    /// Festival wishes, notes and photos; missing only in previews.
    @Environment(FestivalItemJournalStore.self) private var festivalJournal: FestivalItemJournalStore?
    @State private var pastFestivalRatings = PastFestivalRatingsModel()

    /// Only when something is saved from a festival that is over. Checked when Profile
    /// appears, not live: clearing the last saved thing on a screen opened from this row
    /// must not pull the row, and that screen, away.
    @State private var showsPastFestivals = false

    private func checkPastFestivals() {
        showsPastFestivals = !PastFestivalNotes.all(
            entries: festivalJournal?.entries ?? [:], ratings: pastFestivalRatings.ratings
        ).isEmpty
    }

    private var parkStats: [ParkStat] {
        Park.allCases.map { park in
            let rides = allRides.filter { $0.park == park.rawValue }
            return ParkStat(park: park, ridden: rides.filter(\.isRidden).count, total: rides.count)
        }
    }

    /// Ride-ons exclude dining visits, which have their own "Restaurants Visited" figure.
    private var totalRideOns: Int {
        allLogs.filter { log in
            guard let id = log.ride?.id else { return true }
            return RideMasterData.typeByStableID[id]?.isDining != true
        }.count
    }
    /// Dining venues with at least one visit — quick check, detailed log, or a rating.
    private var restaurantsVisited: Int {
        seededEntities.filter { RideMasterData.typeByStableID[$0.id]?.isDining == true && $0.isRidden }.count
    }
    private var totalRidden: Int { allRides.filter(\.isRidden).count }
    private var totalRides: Int { allRides.count }
    private var overallCompletion: Double {
        totalRides > 0 ? Double(totalRidden) / Double(totalRides) : 0
    }

    private var firstLogDate: Date? {
        allLogs.map(\.date).min()
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColor.background.ignoresSafeArea()

                List {
                    // ── Overall stats ─────────────────────────────
                    Section {
                        OverallStatsCard(
                            rideOns: totalRideOns,
                            ridden: totalRidden,
                            restaurantsVisited: restaurantsVisited,
                            total: totalRides,
                            completion: overallCompletion,
                            since: firstLogDate
                        )
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }

                    // ── Shared ratings ────────────────────────────
                    Section {
                        NavigationLink {
                            MyRideRatingsView()
                        } label: {
                            ProfileInfoRow(
                                icon: "star.leadinghalf.filled",
                                label: "My ride ratings",
                                value: ""
                            )
                        }
                        .accessibilityIdentifier("parkio.profile.myRideRatings")

                        if showsPastFestivals {
                            NavigationLink {
                                PastFestivalsView(ratings: pastFestivalRatings)
                            } label: {
                                ProfileInfoRow(
                                    icon: "fork.knife",
                                    label: "Past festivals",
                                    value: ""
                                )
                            }
                            .accessibilityIdentifier("parkio.profile.pastFestivals")
                        }
                    }
                    .listRowBackground(AppColor.card)

                    // ── Per-park progress ─────────────────────────
                    Section(header:
                        Text("By Park")
                            .foregroundStyle(AppColor.textSecondary)
                            .textCase(nil)
                    ) {
                        ForEach(parkStats) { stat in
                            ParkProgressRow(stat: stat)
                                .listRowBackground(AppColor.card)
                        }
                    }

                    // ── Annual passholder tools ─────────────────────
                    Section(header:
                        Text("Annual Passholder")
                            .foregroundStyle(AppColor.textSecondary)
                            .textCase(nil)
                    ) {
                        NavigationLink {
                            ParkVisitsView()
                        } label: {
                            ProfileInfoRow(
                                icon: "ticket.fill",
                                label: "Park Visits",
                                value: "This Year"
                            )
                        }
                    }
                    .listRowBackground(AppColor.card)

                    // ── Appearance ────────────────────────────────
                    Section(header:
                        Text("Appearance")
                            .foregroundStyle(AppColor.textSecondary)
                            .textCase(nil)
                    ) {
                        ForEach(AppearanceMode.allCases) { mode in
                            HStack(spacing: AppSpacing.md) {
                                Image(systemName: mode.icon)
                                    .font(.subheadline)
                                    .foregroundStyle(AppColor.brandPrimary)
                                    .frame(minWidth: 24)
                                Text(mode.label)
                                    .foregroundStyle(AppColor.textPrimary)
                                Spacer()
                                if appearanceManager.mode == mode {
                                    Image(systemName: "checkmark")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppColor.brandPrimary)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                appearanceManager.mode = mode
                                AppHaptic.light()
                            }
                        }
                    }
                    .listRowBackground(AppColor.card)

                    // ── About ─────────────────────────────────────
                    Section(header:
                        Text("About")
                            .foregroundStyle(AppColor.textSecondary)
                            .textCase(nil)
                    ) {
                        ProfileInfoRow(
                            icon: "info.circle",
                            label: "Version",
                            value: (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—")
                        )
                        ProfileInfoRow(icon: "mappin.and.ellipse", label: "Parks", value: "6 parks, \(totalRides) rides")
                        // Data-source attributions required by each source's terms.
                        AttributionLink(title: "Powered by ThemeParks.wiki", urlString: "https://www.themeparks.wiki")
                        AttributionLink(title: "Weather data by Open-Meteo.com", urlString: "https://open-meteo.com")
                        AttributionLink(title: "Some locations © OpenStreetMap contributors", urlString: "https://www.openstreetmap.org/copyright")
                        AttributionLink(title: "Privacy Policy", urlString: "https://parkio.info/privacy/")
                        Text("Parkio is an independent app. It is not affiliated with, endorsed by, or sponsored by The Walt Disney Company. Disney park and attraction names are trademarks of their respective owners.")
                            .font(.footnote)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                    .listRowBackground(AppColor.card)

                    // ── Danger zone ───────────────────────────────
                    Section {
                        Button(role: .destructive) {
                            showResetAlert = true
                        } label: {
                            Label("Reset All Ride Logs", systemImage: "trash")
                        }
                    }
                    .listRowBackground(AppColor.card)
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .onAppear { checkPastFestivals() }
                .task {
                    // Ratings live on the server: ask once per launch, for the row's sake.
                    guard pastFestivalRatings.ratings.isEmpty else { return }
                    await pastFestivalRatings.refresh()
                    checkPastFestivals()
                }
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.large)
            .alert("Reset All Logs?", isPresented: $showResetAlert) {
                Button("Reset", role: .destructive) { resetLogs() }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This will permanently delete all \(allLogs.count) log entries. Your ride list is preserved.")
            }
        }
    }

    private func resetLogs() {
        for log in allLogs {
            modelContext.delete(log)
        }
        try? modelContext.save()
        AppHaptic.warning()
    }
}

// MARK: - Overall Stats Card

private struct OverallStatsCard: View {
    let rideOns: Int
    let ridden: Int
    let restaurantsVisited: Int
    let total: Int
    let completion: Double
    let since: Date?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            // Big number
            VStack(spacing: AppSpacing.xs) {
                Text("\(rideOns)")
                    .font(.system(size: 64, weight: .bold, design: .rounded))
                    .foregroundStyle(AppColor.brandPrimary)
                Text("Total Ride-Ons")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(AppColor.textSecondary)
                if let since = since {
                    Text("since \(Self.dateFormatter.string(from: since))")
                        .font(.caption)
                        .foregroundStyle(AppColor.textTertiary)
                }
            }

            // Stats row
            if dynamicTypeSize.isAccessibilitySize {
                // One figure to a line: a third of the card cut "Unique rides" short.
                VStack(spacing: AppSpacing.md) { miniStats }
            } else {
                HStack {
                    miniStats
                }
            }

            // Restaurants sit beside the ride figures on their own line: a fourth
            // column was too narrow for "Restaurants Visited" at the default text size.
            HStack(spacing: AppSpacing.xs) {
                Image(systemName: "fork.knife")
                    .font(.caption)
                    .foregroundStyle(AppColor.brandGoldDeep)
                    .accessibilityHidden(true)
                Text("\(restaurantsVisited)")
                    .font(.subheadline.bold())
                    .foregroundStyle(AppColor.textPrimary)
                Text("Restaurants Visited")
                    .font(.caption)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Restaurants visited, \(restaurantsVisited)")
            .accessibilityIdentifier("parkio.profile.restaurantsVisited")

            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(AppColor.track).frame(height: 10)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [AppColor.brandPrimary.opacity(0.7), AppColor.brandPrimary],
                                startPoint: .leading, endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * completion, height: 10)
                }
            }
            .frame(height: 10)
        }
        .padding(AppSpacing.cardPadding)
        .background(AppColor.card)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.lg))
        .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 2)
        .padding(.horizontal, AppSpacing.screenEdge)
        .padding(.vertical, AppSpacing.sm)
    }

    @ViewBuilder
    private var miniStats: some View {
        MiniStat(value: "\(ridden)", label: "Unique Rides")
        statDivider
        MiniStat(value: "\(total - ridden)", label: "To Go")
        statDivider
        MiniStat(value: "\(Int(completion * 100))%", label: "Complete")
    }

    @ViewBuilder
    private var statDivider: some View {
        if !dynamicTypeSize.isAccessibilitySize { Divider().frame(height: 28) }
    }
}

private struct MiniStat: View {
    let value: String
    let label: String
    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(AppColor.textPrimary)
            Text(label)
                .font(.caption2)
                .foregroundStyle(AppColor.textTertiary)
                .textCase(.uppercase)
                .tracking(0.3)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Park Progress Row

private struct ParkProgressRow: View {
    let stat: ParkStat

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            AdaptiveStack(stackedSpacing: AppSpacing.xs) {
                HStack {
                    Image(systemName: stat.park.systemImageName)
                        .font(.subheadline)
                        .foregroundStyle(stat.park.accentColor)
                        .frame(minWidth: 20)
                    Text(stat.park.shortName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                }
                AdaptiveSpacer()
                HStack {
                    Text("\(stat.ridden) / \(stat.total)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppColor.textSecondary)
                    Text("\(Int(stat.completion * 100))%")
                        .font(.caption.bold())
                        .foregroundStyle(stat.park.accentColor)
                        .frame(minWidth: 32, alignment: .trailing)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(AppColor.track).frame(height: 5)
                    Capsule()
                        .fill(stat.park.accentColor)
                        .frame(width: geo.size.width * stat.completion, height: 5)
                }
            }
            .frame(height: 5)
        }
        .padding(.vertical, AppSpacing.sm)
    }
}

// MARK: - Info Row

/// A tappable About row that opens an external page (data-source attribution,
/// privacy policy). Row is at least 44 pt tall via the List row default.
private struct AttributionLink: View {
    let title: String
    let urlString: String

    var body: some View {
        if let url = URL(string: urlString) {
            Link(destination: url) {
                Label(title, systemImage: "link")
                    .foregroundStyle(AppColor.textPrimary)
            }
        }
    }
}

private struct ProfileInfoRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(AppColor.brandPrimary)
                .frame(minWidth: 24)
            AdaptiveStack(stackedSpacing: AppSpacing.xxs) {
                Text(label)
                    .foregroundStyle(AppColor.textPrimary)
                AdaptiveSpacer()
                if !value.isEmpty {
                    Text(value)
                        .foregroundStyle(AppColor.textSecondary)
                        .font(.subheadline)
                }
            }
        }
    }
}

#Preview {
    ProfileView()
        .modelContainer(for: [Ride.self, RideLog.self], inMemory: true)
}
