// RideDetailView.swift — Attraction detail sheet (Phase 2 design system)

import SwiftUI
import SwiftData

struct RideDetailView: View {
    @Bindable var ride: Ride

    @Environment(\.modelContext)          private var context
    @Environment(\.dismiss)               private var dismiss
    @Environment(WaitTimeViewModel.self)  private var waitTimeVM

    @State private var selectedDate: Date = Date()
    @State private var showPriceKey = false
    @State private var selectedDiningConsumption: DiningConsumption?

    /// Live wait state for this ride from the cache — nil if park data not loaded
    /// or ride name doesn't match any cached entry.
    private var liveState: LiveRideState? {
        waitTimeVM.fastLiveState(for: ride)
    }

    /// Accent colour derived from the ride's park — no external injection needed.
    private var accentColor: Color {
        Park(rawValue: ride.park)?.accentColor ?? AppColor.brandPrimary
    }

    /// The accent under white text.
    private var accentFill: Color {
        Park(rawValue: ride.park)?.accentFill ?? AppColor.brandFill
    }

    // MARK: - Type helpers

    /// The semantic type of this attraction, resolved from master data.
    private var attractionType: AttractionType {
        RideMasterData.typeByStableID[ride.id] ?? .ride
    }

    /// Static Lightning Lane tier for this attraction (`.none` for most).
    private var lightningLaneTier: LightningLaneTier {
        RideMasterData.lightningLaneByStableID[ride.id] ?? .none
    }

    /// Navigation bar title — reflects the kind of attraction.
    private var detailTitle: String {
        switch attractionType {
        case .characterMeet:                              return "Character Experience"
        case .show, .walkthrough:                         return "Show"
        case .ride, .transport, .future:                  return "Ride"
        case .quickService, .snackStand, .tableService,
             .lounge, .festivalBooth:                     return "Dining"
        }
    }

    /// Past-tense action word used in the hero badge and section headers.
    /// Rides: "Ridden" · Shows & Characters: "Visited"
    private var visitedVerb: String {
        switch attractionType {
        case .ride, .transport, .future: return "Ridden"
        default:                         return "Visited"
        }
    }

    /// Dollar signs plus Disney's range, and the key that explains every band.
    /// A venue with no tier shows the key only — no glyphs and no range.
    @ViewBuilder
    private var diningPriceRow: some View {
        HStack(alignment: .center, spacing: AppSpacing.sm) {
            if let tier = RideMasterData.diningByStableID[ride.id]?.priceTier {
                AdaptiveStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                    Text(tier.displayString)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                    Text(tier.bandText)
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(tier.accessibilityLabel)
            }
            Spacer(minLength: 0)
            DiningPriceKeyButton(
                identifier: "parkio.dining.priceKey.detail",
                isPresented: $showPriceKey
            )
        }
    }

    /// Section header for the date-logging section.
    private var logSectionTitle: String {
        switch attractionType {
        case .characterMeet:                              return "Log a character visit"
        case .show, .walkthrough:                         return "Log a show visit"
        case .ride, .transport, .future:                  return "Log a ride date"
        case .quickService, .snackStand, .tableService,
             .lounge, .festivalBooth:                     return "Log a visit"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColor.background.ignoresSafeArea()

                List {
                    // ── Hero header ───────────────────────────────
                    Section {
                        VStack(alignment: .leading, spacing: AppSpacing.sm) {
                            Text(ride.name)
                                .font(.title2.bold())
                                .foregroundStyle(AppColor.textPrimary)
                            Text("\(ride.park) · \(ride.land)")
                                .font(.subheadline)
                                .foregroundStyle(AppColor.textSecondary)

                            if attractionType.isDining {
                                diningPriceRow
                            }

                            HStack(spacing: AppSpacing.sm) {
                                Image(systemName: ride.isRidden ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(ride.isRidden ? AppColor.success : AppColor.textTertiary)
                                Text(ride.isRidden
                                     ? "\(visitedVerb) \(ride.rideCount)×"
                                     : "Not yet \(visitedVerb.lowercased())")
                                    .font(.callout)
                                    .foregroundStyle(AppColor.textSecondary)
                            }
                            .padding(.top, 2)

                            // ── Lightning Lane (static, per ride) ───────────────
                            // Says only that the ride takes part; never today's
                            // availability, return time or price.
                            if let line = lightningLaneTier.detailLine {
                                Label(line, systemImage: "bolt.fill")
                                    .font(.footnote)
                                    .foregroundStyle(AppColor.textSecondary)
                                    .labelStyle(LightningLaneLabelStyle())
                                    .accessibilityIdentifier("parkio.detail.lightningLane")
                                    .padding(.top, AppSpacing.xs)
                            }

                            // ── Live wait time badge (rides/shows only) ────────
                            // Hidden for dining — wait times are not applicable.
                            // Shows live state when cached data is available;
                            // shows a loading chip when a fetch is in progress;
                            // shows nothing when data is unavailable (no cache yet).
                            if !attractionType.isDining {
                                if let state = liveState {
                                    HStack(spacing: AppSpacing.xs) {
                                        Image(systemName: "clock.fill")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(state.waitColor)
                                        Text(state.waitDisplay)
                                            .font(.callout.weight(.semibold))
                                            .foregroundStyle(state.waitColor)
                                    }
                                    .padding(.horizontal, AppSpacing.sm)
                                    .padding(.vertical, AppSpacing.xs)
                                    .background(state.waitColor.opacity(0.12))
                                    .clipShape(Capsule())
                                    .padding(.top, AppSpacing.xs)
                                } else if waitTimeVM.isLoadingActivePark {
                                    HStack(spacing: AppSpacing.xs) {
                                        ProgressView()
                                            .scaleEffect(0.65)
                                            .tint(AppColor.textTertiary)
                                        Text("Getting wait time…")
                                            .font(.caption)
                                            .foregroundStyle(AppColor.textTertiary)
                                    }
                                    .padding(.top, AppSpacing.xs)
                                }
                            }
                        }
                        .padding(.vertical, AppSpacing.sm)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("parkio.detail.hero")
                    } footer: {
                        // The credit sits under the card, not in it: a link inside a List
                        // row takes every tap on the row, so tapping "Not yet ridden"
                        // opened ThemeParks.wiki.
                        if lightningLaneTier.detailLine != nil {
                            ThemeParksAttribution()
                        }
                    }
                    .listRowBackground(AppColor.card)

                    // ── My Day ────────────────────────────────────
                    Section {
                        AddToPlanMenu(target: PlanTarget(ride: ride)) { isPlanned in
                            // Not a Label: a Label in a menu in a List row keeps to one line
                            // and was cut to "Add to…" at the largest text size.
                            HStack(spacing: AppSpacing.sm) {
                                Image(systemName: isPlanned ? "calendar.badge.checkmark" : "calendar.badge.plus")
                                Text(isPlanned ? "On My Day" : "Add to My Day")
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                                .font(.body.weight(.semibold))
                                .foregroundStyle(isPlanned ? AppColor.success : accentColor)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("parkio.detail.addToMyDay")
                    }
                    .listRowBackground(AppColor.card)

                    // ── Dining context (dining only) ─────────────
                    // Phase 2: recommendation summary + rating section.
                    // DiningRecommendationSection renders above DiningRatingSection
                    // so guests see context ("Loved this last trip · Jul 3") before
                    // the edit controls. Neither section affects ride/show flows.
                    // Gate 6 order — three distinct concepts, most-shared first:
                    //   Parkio Community  → what other Parkio guests rated, /5
                    //   Parkio editorial  → Parkio's own take, /10, in the banner
                    //   Your private notes→ the guest's journal, never uploaded
                    if attractionType.isDining {
                        // Only venues the ratings backend accepts get Community
                        // UI and make a request — an absent section rather than
                        // an apologetic one for the rest.
                        if let venueKey = CommunityRatingService.venueKey(forStableID: ride.id) {
                            CommunityRatingSection(
                                venueKey:    venueKey,
                                venueName:   ride.name,
                                accentColor: accentColor,
                                ride:        ride
                            )
                        }
                        DiningRecommendationSection(ride: ride, accentColor: accentColor)
                        DiningRatingSection(ride: ride, accentColor: accentColor)
                    }

                    // ── Shared ride rating (rides, shows, walkthroughs; not dining) ─
                    // Overall only, half stars, shared with every Parkio guest. It is
                    // separate from logging: rating a ride never logs it. Attractions
                    // without a rideKey simply have no card.
                    if !attractionType.isDining,
                       let rideKey = CommunityRatingService.rideKey(forStableID: ride.id) {
                        CommunityRatingSection(
                            rideKey:     rideKey,
                            rideName:    ride.name,
                            accentColor: accentColor
                        )
                    }

                    // ── Log a visit ──────────────────────────────
                    Section(logSectionTitle) {
                        if attractionType.isDining {
                            Picker("What did you have?", selection: $selectedDiningConsumption) {
                                Text("Select…").tag(DiningConsumption?.none)
                                ForEach(DiningConsumption.allCases) { consumption in
                                    Text(consumption.displayName).tag(Optional(consumption))
                                }
                            }
                            .pickerStyle(.menu)
                            .accessibilityIdentifier("parkio.dining.consumption-picker")

                            if selectedDiningConsumption == nil {
                                Text("Choose what you had before logging this visit.")
                                    .font(.caption)
                                    .foregroundStyle(AppColor.textTertiary)
                            }
                        }

                        DatePicker(
                            "Date",
                            selection: $selectedDate,
                            in: ...Date(),
                            displayedComponents: [.date, .hourAndMinute]
                        )
                        .datePickerStyle(.graphical)
                        .tint(Park(rawValue: ride.park)?.calendarTint ?? AppColor.calendarTint)

                        Button(action: logDate) {
                            // Not a Label: a list colours a Label's icon like a link, not like the button's words.
                            HStack(spacing: AppSpacing.sm) {
                                Image(systemName: "plus.circle.fill").accessibilityHidden(true)
                                Text("Add date")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(accentFill)
                        .disabled(attractionType.isDining && selectedDiningConsumption == nil)
                    }
                    .listRowBackground(AppColor.card)

                    // ── Logged dates ──────────────────────────────
                    Section("Logged dates") {
                        if ride.logs.isEmpty {
                            Text("No dates logged yet.")
                                .foregroundStyle(AppColor.textTertiary)
                        } else {
                            ForEach(ride.sortedLogs) { log in
                                HStack {
                                    Image(systemName: "calendar")
                                        .foregroundStyle(accentColor)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(log.date, style: .date)
                                            .foregroundStyle(AppColor.textPrimary)
                                        if attractionType.isDining {
                                            Text(log.diningConsumption?.displayName ?? "Not specified")
                                                .font(.caption)
                                                .foregroundStyle(AppColor.textSecondary)
                                        }
                                    }
                                    Spacer()
                                    Text(log.date, style: .time)
                                        .font(.caption)
                                        .foregroundStyle(AppColor.textSecondary)
                                }
                            }
                            .onDelete(perform: deleteLogs)
                        }
                    }
                    .listRowBackground(AppColor.card)

                    // ── Danger zone ───────────────────────────────
                    if ride.isRidden {
                        Section {
                            Button(role: .destructive, action: markUnridden) {
                                Label("Clear all logs (mark unridden)", systemImage: "arrow.counterclockwise")
                            }
                        }
                        .listRowBackground(AppColor.card)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .accessibilityIdentifier("parkio.dining.detail")
            .navigationTitle(detailTitle)
            .navigationDestination(isPresented: $showPriceKey) {
                DiningPriceKeyScreen()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                        .tint(accentColor)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: toggleRidden) {
                        Image(systemName: ride.isRidden ? "checkmark.circle.fill" : "circle")
                    }
                    .tint(accentColor)
                    .accessibilityLabel(ride.isRidden
                                        ? "Mark as not \(visitedVerb.lowercased())"
                                        : "Mark \(visitedVerb.lowercased()) today")
                    .accessibilityIdentifier("parkio.detail.checkToggle")
                }
            }
        }
    }

    // MARK: - Actions

    private func logDate() {
        let log = RideLog(
            date: selectedDate,
            ride: ride,
            diningConsumption: attractionType.isDining ? selectedDiningConsumption : nil
        )
        context.insert(log)
        ride.logs.append(log)
        try? context.save()
        selectedDiningConsumption = nil
        AppHaptic.success()
    }

    private func deleteLogs(at offsets: IndexSet) {
        let sorted = ride.sortedLogs
        for index in offsets {
            let log = sorted[index]
            context.delete(log)
            if let i = ride.logs.firstIndex(where: { $0.persistentModelID == log.persistentModelID }) {
                ride.logs.remove(at: i)
            }
        }
        try? context.save()
    }

    private func toggleRidden() {
        // Dining: a quick check logs today's visit ("Not specified") and unchecking
        // removes only that visit — never an older or a detailed one.
        if attractionType.isDining {
            let nowChecked = DiningQuickCheck.toggle(ride, in: context)
            nowChecked ? AppHaptic.success() : AppHaptic.light()
            return
        }
        if ride.isRidden {
            markUnridden()
        } else {
            let log = RideLog(date: Date(), ride: ride)
            context.insert(log)
            ride.logs.append(log)
            try? context.save()
            AppHaptic.success()
        }
    }

    private func markUnridden() {
        for log in ride.logs {
            context.delete(log)
        }
        ride.logs.removeAll()
        try? context.save()
    }
}

/// Icon beside wrapping text, top-aligned — Label's default style centres the icon.
private struct LightningLaneLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.xs) {
            configuration.icon
                .foregroundStyle(AppColor.brandGoldDeep)
            configuration.title
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
