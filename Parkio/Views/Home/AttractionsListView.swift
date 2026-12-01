// AttractionsListView.swift — Full park attractions list, opened from Home "Up Next" section.
//
// Architecture:
//   • Receives the already-loaded park rides from HomeView. This keeps the pushed
//     destination lightweight: no SwiftData @Query is initialized during navigation.
//   • Data: WaitTimeViewModel + MyDayStore from @Environment — no new view models needed.
//   • Search: inline bar above the chip strip; filters by name and land, case-insensitive.
//   • Sorting: four modes — wait ascending, name A–Z, open first, by land.
//   • Filtering: "Open only" chip; stacks with search and sort.
//   • Dining service: All / Quick service / Sit-down, shown only while the
//     Dining category is selected. Default All. Does not change venue data.
//   • By Land: LazyVStack(pinnedViews: [.sectionHeaders]) gives sticky land headers.
//   • My Day: context menu per row with auto-dismiss toast.
//   • Favorites: star-icon toggle; favorites always sort to the top in all modes.
//     Persisted per-park in UserDefaults as a JSON-encoded Set<String>.
//   • Recently Viewed: removed. Legacy `recentlyViewed_*` UserDefaults keys are left
//     inert (not cleared) to avoid silent data loss on a downgrade path.
//
// Performance model:
//   The original freeze: liveState(matching:) ran two full linear scans of liveRides,
//   calling normalizedForMatching() on every element on every scan — O(N × 2M) string
//   allocations per makeSnapshot() invocation, where N = rides, M = live states.
//   Combined with @Observable re-rendering the view on every connectivity tick, this
//   continuously saturated the main thread.
//
//   Fix (two files):
//     WaitTimeViewModel now maintains normalizedLiveIndex — a [String: LiveRideState]
//     keyed by pre-normalized name, rebuilt once per liveRides assignment via didSet.
//     Cost: O(M) normalizations, paid once per data fetch (~3 min interval).
//
//     AttractionsListView.makeSnapshot() calls waitTimeVM.fastLiveState(for: ride)
//     per ride.  fastLiveState() normalizes ride.name once (O(1) string work) then
//     does an O(1) dict lookup into normalizedLiveIndex.  Total per-render cost:
//     O(N) normalizations + O(N) lookups — down from O(N × 2M) normalization calls.
//
//     Because fastLiveState() reads normalizedLiveIndex (a tracked @Observable
//     property), views that call it auto-register it as a body dependency and
//     re-render when new fetch data arrives — no manual .onChange or @State cache needed.
//
// Navigation:
//   Pushed via NavigationStack's .navigationDestination(isPresented:) in HomeView.
//   Does NOT wrap in its own NavigationStack.

import SwiftUI
import SwiftData

// MARK: - Category filter

enum AttractionCategoryFilter: String, CaseIterable, Identifiable {
    case all        = "All"
    case rides      = "Rides"
    case shows      = "Shows"
    case characters = "Characters"
    case dining     = "Dining"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .all:        return "list.bullet"
        case .rides:      return "bolt.fill"
        case .shows:      return "theatermasks.fill"
        case .characters: return "person.fill.checkmark"
        case .dining:     return "fork.knife"
        }
    }

    /// AttractionTypes that pass through this filter. nil = all types allowed.
    var allowedTypes: Set<AttractionType>? {
        switch self {
        case .all:        return nil
        case .rides:      return [.ride, .transport]
        case .shows:      return [.show, .walkthrough]
        case .characters: return [.characterMeet]
        case .dining:     return [.quickService, .snackStand, .tableService, .lounge, .festivalBooth]
        }
    }
}

// MARK: - Sort mode

enum AttractionSort: String, CaseIterable, Identifiable {
    case waitAscending = "Wait: Low → High"
    case nameAZ        = "Name A–Z"
    case statusOpen    = "Open First"
    case byLand        = "By Land"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .waitAscending: return "clock"
        case .nameAZ:        return "textformat.abc"
        case .statusOpen:    return "checkmark.circle"
        case .byLand:        return "map"
        }
    }
}

// MARK: - LandSection

private struct LandSection: Identifiable {
    let land:       String
    let rides:      [Ride]
    let openCount:  Int
    /// Ride-only count for this land, matching openCount's eligibility rule.
    /// Deliberately distinct from `rides.count`, which may include dining
    /// venues/shows/character meets when the category filter is "All" — the
    /// rows themselves are unaffected, only this header-summary figure.
    let rideTotal:  Int
    var id: String  { land }
}

// MARK: - RenderSnapshot

/// All derived data computed once per body render.
/// liveMap is keyed by ride.id and built from WaitTimeViewModel.fastLiveState(for:) —
/// O(1) per ride.  plannedIds and favoriteIds use Sets for O(1) membership tests per row.
private struct RenderSnapshot {
    let liveMap:             [String: LiveRideState]   // ride.id → state
    let plannedIds:          Set<String>               // planned ride IDs
    let favoriteIds:         Set<String>               // favorited ride IDs
    let openCount:           Int
    let totalRideCount:      Int                       // ride-only denominator, matches openCount's eligibility rule
    let rides:               [Ride]                    // non-favorite, pre-sorted; empty when byLand
    let sections:            [LandSection]             // pre-grouped, non-favorite; empty when not byLand
    let favoriteRides:       [Ride]                    // favorited rides, name-sorted
    let downRides:           [Ride]                    // live status DOWN (trusted data only)
    let refurbRides:         [Ride]                    // live status REFURBISHMENT (trusted data only)
}

// MARK: - AttractionsListView

struct AttractionsListView: View {

    let park: Park

    // ── Data ─────────────────────────────────────────────────────────────────
    private let rides: [Ride]
    @Environment(WaitTimeViewModel.self)   private var waitTimeVM
    @Environment(MyDayStore.self)          private var myDayStore
    @Environment(DiningRatingStore.self)   private var diningRatingStore

    // ── UI state ──────────────────────────────────────────────────────────────
    @State private var sort:              AttractionSort           = .waitAscending
    @State private var openOnly:          Bool                     = false
    @State private var categoryFilter:    AttractionCategoryFilter = .all
    @State private var diningServiceFilter: DiningServiceFilter   = .all
    @State private var searchText:        String                   = ""
    @State private var toastMessage:      String?        = nil
    @State private var favoriteIds:       Set<String>    = []
    @State private var downExpanded:      Bool           = false
    @State private var refurbExpanded:    Bool           = false
    @FocusState private var searchFocused: Bool

    // ── Community ratings (Gate 7) ────────────────────────────────────────────
    //
    // Server-owned, read once for the whole park and held here for the life of
    // this screen. Deliberately NOT SwiftData, NOT UserDefaults and NOT
    // DiningRatingStore — that store is the guest's private journal and must
    // stay device-only. Nothing here is persisted.
    //
    // Keyed by venueKey, which is why an ineligible venue simply has no entry.
    @State private var communityRatings: [String: CommunityRatingSummary] = [:]
    @State private var communityLoad: CommunityLoadState = .notLoaded

    private enum CommunityLoadState: Equatable {
        case notLoaded
        case loading
        case loaded
        /// Ratings could not be read. Distinct from "loaded with none", though
        /// both render the same way: no line at all.
        case unavailable
    }

    // MARK: - Init
    //
    // Keep this view free of @Query. SwiftData query setup/fetch happens
    // synchronously as the destination is constructed, before body is evaluated;
    // on larger stores that can stall the Home -> All Attractions push even if
    // this view's body is reduced to a trivial Text.

    init(
        park: Park,
        rides: [Ride] = [],
        initialCategoryFilter: AttractionCategoryFilter = .all,
        initialDiningServiceFilter: DiningServiceFilter = .all
    ) {
        self.park = park
        self.rides = rides
            .filter { $0.park == park.rawValue }
            .sorted { $0.order < $1.order }
        _categoryFilter = State(initialValue: initialCategoryFilter)
        _diningServiceFilter = State(initialValue: initialDiningServiceFilter)

        // Load persisted favorites for this park
        let favKey = "favorites_\(park.rawValue)"
        if let data    = UserDefaults.standard.data(forKey: favKey),
           let decoded = try? JSONDecoder().decode(Set<String>.self, from: data) {
            _favoriteIds = State(initialValue: decoded)
        }
        // Note: `recentlyViewed_<park>` UserDefaults keys are intentionally not
        // cleared here — they are left inert to avoid data loss on any downgrade path.
    }

    // MARK: - Snapshot builder
    //
    // Called once at the top of body.
    //
    // liveMap construction: O(N) calls to fastLiveState(for:).
    //   fastLiveState normalizes ride.name once, then does an O(1) dict lookup
    //   into WaitTimeViewModel.normalizedLiveIndex (pre-built by the ViewModel).
    //   Reading normalizedLiveIndex registers it as a body dependency, so the
    //   view auto-re-renders when the ViewModel receives new data — no manual
    //   .onChange triggers needed.
    //
    // All subsequent filtering, sorting, and grouping uses liveMap[ride.id] — O(1).

    private func makeSnapshot() -> RenderSnapshot {
        // Build per-render live map — O(N) fastLiveState calls, each O(1)
        var liveMap = [String: LiveRideState](minimumCapacity: rides.count)
        for ride in rides {
            liveMap[ride.id] = waitTimeVM.fastLiveState(for: ride)
        }

        // Planned-ID set — O(MyDayItems) once per render
        let plannedIds = Set(myDayStore.items.compactMap(\.rideId))

        // Park-wide open count — rides only. Both sides of the ratio must use
        // the same eligibility rule (RideMasterData.typeByStableID == .ride);
        // the previous unfiltered version counted dining venues, shows, and
        // character meets in the denominator (and, since they almost never
        // post a live "open" status, effectively never in the numerator),
        // which is exactly how a 60-entity Magic Kingdom park list with only
        // 22 real rides produced "21/60" instead of "21/22".
        let rideOnlyEntities = rides.filter { RideMasterData.typeByStableID[$0.id] == .ride }
        let openCount = rideOnlyEntities.filter {
            liveMap[$0.id]?.status.isRideable == true
        }.count
        let totalRideCount = rideOnlyEntities.count

        // Search filter — pure text match, no ViewModel access
        let trimmed = searchText.trimmingCharacters(in: .whitespaces)
        let isSearching = !trimmed.isEmpty
        let searched: [Ride]
        if trimmed.isEmpty {
            searched = Array(rides)
        } else {
            let q = trimmed.lowercased()
            searched = rides.filter {
                $0.name.lowercased().contains(q) ||
                $0.land.lowercased().contains(q)
            }
        }

        // Open-only filter
        let afterOpenOnly = openOnly
            ? searched.filter { liveMap[$0.id]?.status.isRideable == true }
            : searched

        // Category filter — uses the static O(1) typeByStableID lookup.
        // Character meets and shows without live wait data are always included
        // regardless of the openOnly chip (they have no live state to compare).
        let filtered: [Ride]
        if let allowedTypes = categoryFilter.allowedTypes {
            filtered = afterOpenOnly.filter { ride in
                // Rides not in typeByStableID are excluded from category tabs rather
                // than silently defaulted to .ride, which would mis-categorise them.
                guard let type = RideMasterData.typeByStableID[ride.id] else { return false }
                return allowedTypes.contains(type)
            }
        } else {
            filtered = afterOpenOnly
        }

        // Service style applies only while Dining is the category. All keeps
        // every venue the category filter already accepted. Ride, show, and
        // character lists do not consult this filter.
        let serviceFiltered: [Ride]
        if categoryFilter == .dining && diningServiceFilter != .all {
            serviceFiltered = filtered.filter { ride in
                guard let type = RideMasterData.typeByStableID[ride.id] else { return false }
                return diningServiceFilter.includes(type)
            }
        } else {
            serviceFiltered = filtered
        }

        // Temporarily down / refurbishment placement. Only trusted live data moves
        // a ride out of the main list (see AttractionAvailability); dining never
        // has a live status. The remaining filters have already been applied, so
        // each section honours search, category and Open only.
        let now = Date()
        var visibleRides: [Ride] = []
        var downList:     [Ride] = []
        var refurbList:   [Ride] = []
        for ride in serviceFiltered {
            let isDining = RideMasterData.typeByStableID[ride.id]?.isDining ?? false
            switch isDining ? .available : AttractionAvailability.group(for: liveMap[ride.id], now: now) {
            case .available:       visibleRides.append(ride)
            case .temporarilyDown: downList.append(ride)
            case .refurbishment:   refurbList.append(ride)
            }
        }

        // Partition into favorites and non-favorites (both from filtered set)
        let favSet      = favoriteIds
        let favRides    = visibleRides
            .filter { favSet.contains($0.id) }
            .sorted { $0.name < $1.name }
        let nonFavRides = visibleRides.filter { !favSet.contains($0.id) }

        // ── Sort / group ───────────────────────────────────────────────────────
        // When the Dining filter is active, bypass the ride-star favorites split
        // and apply dining-specific sort: (1) heart-favorited venues first,
        // (2) highest personal rating, (3) A–Z.  Unrated venues (no entry in
        // DiningRatingStore) sort last.  Ride sorting is completely unaffected.
        let currentRides:     [Ride]
        let currentSections:  [LandSection]
        let resolvedFavRides: [Ride]

        if categoryFilter == .dining {
            resolvedFavRides = []
            currentSections  = []
            currentRides     = visibleRides.sorted { lhs, rhs in
                let lRating = diningRatingStore.rating(for: lhs.id)
                let rRating = diningRatingStore.rating(for: rhs.id)
                let lFav    = lRating?.isFavorite ?? false
                let rFav    = rRating?.isFavorite ?? false
                let lRate   = lRating?.rating ?? 0
                let rRate   = rRating?.rating ?? 0
                if lFav != rFav   { return lFav }
                if lRate != rRate { return lRate > rRate }
                return lhs.name < rhs.name
            }
        } else if sort == .byLand {
            resolvedFavRides = favRides
            currentRides     = []
            currentSections  = makeLandSections(from: nonFavRides, liveMap: liveMap)
        } else {
            resolvedFavRides = favRides
            currentSections  = []
            currentRides     = sortedRides(nonFavRides, liveMap: liveMap)
        }

        return RenderSnapshot(
            liveMap:        liveMap,
            plannedIds:     plannedIds,
            favoriteIds:    favSet,
            openCount:      openCount,
            totalRideCount: totalRideCount,
            rides:          currentRides,
            sections:       currentSections,
            favoriteRides:  resolvedFavRides,
            downRides:      sortedUnavailable(downList),
            refurbRides:    sortedUnavailable(refurbList)
        )
    }

    // MARK: - Community ratings

    /// Every rateable venueKey in this park's stable dataset.
    ///
    /// Derived from `rides`, which is built once in `init` and never changes —
    /// NOT from the render snapshot. That is the whole trick: search text,
    /// category, sort and Open Now all reshape the *displayed subset*, and none
    /// of them can alter this list, so none of them can trigger a refetch.
    ///
    /// The 24 venues outside the pilot resolve to nil and are never requested.
    private var eligibleVenueKeys: [String] {
        rides.compactMap { CommunityRatingService.venueKey(forStableID: $0.id) }
    }

    /// One bulk read for the whole park. EPCOT is 42 keys, DHS is 20 — one
    /// request each, never one per card.
    ///
    /// Idempotent: SwiftUI may run `.task` again on redraw, and a second call
    /// while loaded or in flight is a no-op.
    private func loadCommunityRatingsIfNeeded() async {
        guard communityLoad == .notLoaded else { return }
        let keys = eligibleVenueKeys
        guard !keys.isEmpty else {
            communityLoad = .loaded
            return
        }
        communityLoad = .loading
        do {
            // A public read: sends no credential, provisions no identity, and
            // touches no Keychain. Browsing Dining leaves the guest anonymous.
            let summaries = try await CommunityRatingService().summaries(venueKeys: keys)
            communityRatings = summaries
            communityLoad = .loaded
        } catch {
            // Progressive enhancement: the list is already fully usable, so a
            // failure just means no Community lines. Never a fabricated zero,
            // never an error row, and no retry.
            communityRatings = [:]
            communityLoad = .unavailable
        }
    }

    /// Pull-to-refresh: re-read the park's aggregates once.
    ///
    /// Resets the guard so the read actually happens, but is still a single
    /// bulk request — never one per row.
    private func refreshCommunityRatings() async {
        communityLoad = .notLoaded
        await loadCommunityRatingsIfNeeded()
    }

    /// The Community summary for a row, or nil when the venue is ineligible,
    /// unrated, or ratings could not be read.
    private func communitySummary(for ride: Ride) -> CommunityRatingSummary? {
        guard let key = CommunityRatingService.venueKey(forStableID: ride.id) else { return nil }
        return communityRatings[key]
    }

    // MARK: - Sort helper

    private func sortedRides(_ input: [Ride], liveMap: [String: LiveRideState]) -> [Ride] {
        var result = input
        switch sort {
        case .waitAscending:
            result.sort { lhs, rhs in
                let lState = liveMap[lhs.id]
                let rState = liveMap[rhs.id]
                let lOpen  = lState?.status.isRideable ?? false
                let rOpen  = rState?.status.isRideable ?? false
                if lOpen != rOpen { return lOpen }
                if lOpen && rOpen {
                    return (lState?.waitMinutes ?? 999) < (rState?.waitMinutes ?? 999)
                }
                return lhs.name < rhs.name
            }
        case .nameAZ:
            result.sort { $0.name < $1.name }
        case .statusOpen:
            result.sort { lhs, rhs in
                let lOpen = liveMap[lhs.id]?.status.isRideable ?? false
                let rOpen = liveMap[rhs.id]?.status.isRideable ?? false
                if lOpen != rOpen { return lOpen }
                return lhs.name < rhs.name
            }
        case .byLand:
            result.sort { $0.name < $1.name }
        }
        return result
    }

    /// Order inside the down / refurbishment sections. By Land keeps land order
    /// then name; every other mode uses the chosen sort (none of those wait-sort
    /// differently for unavailable rides, which have no wait).
    private func sortedUnavailable(_ input: [Ride]) -> [Ride] {
        guard sort == .byLand else {
            return input.sorted { $0.name < $1.name }
        }
        let landOrder = park.lands
        return input.sorted { lhs, rhs in
            let l = landOrder.firstIndex(of: lhs.land) ?? Int.max
            let r = landOrder.firstIndex(of: rhs.land) ?? Int.max
            if l != r { return l < r }
            return lhs.name < rhs.name
        }
    }

    // MARK: - Land-grouping helper

    private func makeLandSections(
        from input: [Ride],
        liveMap:    [String: LiveRideState]
    ) -> [LandSection] {
        let grouped = Dictionary(grouping: input) {
            $0.land.trimmingCharacters(in: .whitespaces).isEmpty ? "Other" : $0.land
        }

        return grouped
            .map { land, landRides in
                let sorted = landRides.sorted { lhs, rhs in
                    let lState = liveMap[lhs.id]
                    let rState = liveMap[rhs.id]
                    let lOpen  = lState?.status.isRideable ?? false
                    let rOpen  = rState?.status.isRideable ?? false
                    if lOpen != rOpen { return lOpen }
                    if lOpen && rOpen {
                        return (lState?.waitMinutes ?? 999) < (rState?.waitMinutes ?? 999)
                    }
                    return lhs.name < rhs.name
                }
                let sectionRideOnly = landRides.filter { RideMasterData.typeByStableID[$0.id] == .ride }
                let sectionOpen = sectionRideOnly.filter {
                    liveMap[$0.id]?.status.isRideable == true
                }.count
                return LandSection(land: land, rides: sorted, openCount: sectionOpen, rideTotal: sectionRideOnly.count)
            }
            .sorted { lhs, rhs in
                if lhs.land == "Other" { return false }
                if rhs.land == "Other" { return true }
                return lhs.land < rhs.land
            }
    }

    // MARK: - Favorites helpers

    private func toggleFavorite(for ride: Ride) {
        AppHaptic.selection()
        withAnimation(AppMotion.quick) {
            if favoriteIds.contains(ride.id) {
                favoriteIds.remove(ride.id)
                showToast("Removed from Favorites")
            } else {
                favoriteIds.insert(ride.id)
                showToast("Added to Favorites")
            }
        }
        saveFavorites()
    }

    private func saveFavorites() {
        let key = "favorites_\(park.rawValue)"
        if let data = try? JSONEncoder().encode(favoriteIds) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    // MARK: - Empty state helpers (cheap — no ViewModel access)

    private var emptyTitle: String {
        if !searchText.isEmpty { return "No results" }
        if categoryFilter == .dining && diningServiceFilter != .all {
            return "No \(diningServiceFilter.title.lowercased())"
        }
        if openOnly && categoryFilter != .all { return "No open \(categoryFilter.rawValue.lowercased())" }
        if openOnly             { return "No open attractions" }
        if categoryFilter != .all { return "No \(categoryFilter.rawValue.lowercased()) listed" }
        return "No attractions"
    }

    private var emptySubtitle: String {
        let hasSearch = !searchText.isEmpty
        if hasSearch && openOnly {
            return "No open attractions match \"\(searchText)\". Try clearing the search or filters."
        }
        if hasSearch && categoryFilter == .dining && diningServiceFilter != .all {
            return "No \(diningServiceFilter.title.lowercased()) matches \"\(searchText)\". Try another service filter."
        }
        if hasSearch {
            return "No attractions match \"\(searchText)\". Check the spelling or try a different term."
        }
        if categoryFilter == .dining && diningServiceFilter != .all {
            return "Switch the service filter to All to see every dining venue."
        }
        if openOnly {
            return "Remove the Open Only filter to see all attractions."
        }
        if categoryFilter != .all {
            return "Switch the category to All to see every attraction."
        }
        return "Attraction data is not available right now. Pull to refresh."
    }

    // MARK: - Body

    var body: some View {
        // Build snapshot once.  liveMap construction reads waitTimeVM.normalizedLiveIndex
        // (tracked) via fastLiveState — registers it as a dependency so the view
        // re-renders automatically when the ViewModel receives fresh fetch data.
        let snap = makeSnapshot()

        // Determine whether anything at all is renderable
        let hasContent: Bool = {
            let hasUnavailable = !snap.downRides.isEmpty || !snap.refurbRides.isEmpty
            if sort == .byLand {
                return !snap.sections.isEmpty || !snap.favoriteRides.isEmpty || hasUnavailable
            } else {
                return !snap.rides.isEmpty || !snap.favoriteRides.isEmpty || hasUnavailable
            }
        }()

        ZStack {
            AppColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                searchBar

                filterChipStrip(openCount: snap.openCount, totalRideCount: snap.totalRideCount)
                    .padding(.horizontal, AppSpacing.screenEdge)
                    .padding(.vertical, AppSpacing.sm)

                if categoryFilter == .dining {
                    diningPriceKeyHeader
                    HolidayFestivalEntryRow(park: park)
                }

                Divider()

                Group {
                    if !hasContent {
                        emptyState
                    } else if sort == .byLand {
                        landGroupedList(snap: snap)
                    } else {
                        rideList(snap: snap)
                    }
                }
            }
        }
        // ── Toast overlay ─────────────────────────────────────────────────────
        .overlay(alignment: .bottom) {
            if let msg = toastMessage {
                Text(msg)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, AppSpacing.xl)
                    .padding(.vertical, AppSpacing.md)
                    .background(AppColor.textPrimary.opacity(0.88), in: Capsule())
                    .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 4)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    .padding(.bottom, AppSpacing.xxl)
            }
        }
        .animation(AppMotion.standard, value: toastMessage)
        .navigationTitle("All Attractions")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) { sortMenu }
        }
        // Keyed on the park, not on any filter state, so this runs once per
        // presentation of the list rather than once per redraw.
        .task(id: park.rawValue) {
            await loadCommunityRatingsIfNeeded()
        }
    }

    // MARK: - Search bar

    private var searchBar: some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(.body)
                .foregroundStyle(AppColor.textTertiary)

            TextField("Search attractions", text: $searchText)
                .font(.body)
                .foregroundStyle(AppColor.textPrimary)
                .tint(park.accentColor)
                .focused($searchFocused)
                .submitLabel(.search)
                .onSubmit { searchFocused = false }
                .accessibilityIdentifier("parkio.attractions.search")

            if !searchText.isEmpty {
                Button {
                    searchText    = ""
                    searchFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(AppColor.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("parkio.attractions.search.clear")
                .accessibilityLabel("Clear search")
                .transition(.opacity.combined(with: .scale(scale: 0.85)))
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, 9)
        .background(AppColor.skeleton.opacity(0.55), in: RoundedRectangle(cornerRadius: AppRadius.md))
        .padding(.horizontal, AppSpacing.screenEdge)
        .padding(.top, AppSpacing.sm)
        .padding(.bottom, AppSpacing.xs)
        .animation(AppMotion.quick, value: searchText.isEmpty)
    }

    // MARK: - Filter chip strip

    private func filterChipStrip(openCount: Int, totalRideCount: Int) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {

            // Row 1: open count + open-only toggle
            HStack(spacing: AppSpacing.sm) {
                Text("\(openCount) of \(totalRideCount) rides open")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppColor.textSecondary)
                    .monospacedDigit()

                Spacer()

                Button {
                    withAnimation(AppMotion.quick) { openOnly.toggle() }
                    AppHaptic.selection()
                } label: {
                    HStack(spacing: AppSpacing.xs) {
                        Image(systemName: openOnly ? "checkmark.circle.fill" : "circle")
                            .font(.caption.weight(.semibold))
                        Text("Open only")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(openOnly ? .white : park.accentColor)
                    .padding(.horizontal, AppSpacing.md)
                    .padding(.vertical, AppSpacing.xs)
                    .background(openOnly ? park.accentColor : park.accentColor.opacity(0.10))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .animation(AppMotion.quick, value: openOnly)
            }

            // Row 2: category selector chips (All / Rides / Shows / Characters)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AppSpacing.xs) {
                    ForEach(AttractionCategoryFilter.allCases) { cat in
                        let selected = categoryFilter == cat
                        Button {
                            withAnimation(AppMotion.quick) { categoryFilter = cat }
                            AppHaptic.selection()
                        } label: {
                            HStack(spacing: AppSpacing.xxs) {
                                Image(systemName: cat.systemImage)
                                    .font(.system(size: 10, weight: .bold))
                                Text(cat.rawValue)
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(selected ? .white : AppColor.textSecondary)
                            .padding(.horizontal, AppSpacing.sm)
                            .padding(.vertical, AppSpacing.xxs + 2)
                            .background(
                                selected
                                    ? park.accentColor
                                    : AppColor.skeleton.opacity(0.55)
                            )
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .animation(AppMotion.quick, value: selected)
                    }
                }
            }

            // Row 3: dining service style. Only while Dining is selected —
            // the other categories are not dining lists.
            if categoryFilter == .dining {
                DiningServiceFilterBar(
                    selection: $diningServiceFilter,
                    accent: park.accentColor
                )
            }
        }
    }

    // MARK: - Dining price key

    /// Visible only while the Dining filter is on, which is how the dining
    /// list opens. Dollar signs on those rows have no words of their own.
    private var diningPriceKeyHeader: some View {
        HStack(spacing: AppSpacing.sm) {
            Text("Prices")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColor.textPrimary)
            Spacer()
            DiningPriceKeyButton(identifier: "parkio.dining.priceKey.list")
        }
        .padding(.horizontal, AppSpacing.screenEdge)
    }

    // MARK: - Sort menu

    private var sortMenu: some View {
        Menu {
            ForEach(AttractionSort.allCases) { option in
                Button {
                    withAnimation(AppMotion.quick) { sort = option }
                } label: {
                    Label(
                        option.rawValue,
                        systemImage: sort == option ? "checkmark" : option.systemImage
                    )
                }
            }
        } label: {
            Label("Sort", systemImage: "arrow.up.arrow.down")
                .labelStyle(.iconOnly)
                .font(.body.weight(.medium))
                .foregroundStyle(park.accentColor)
        }
    }

    // MARK: - Flat ride list
    //
    // Renders up to two stacked cards:
    //   1. Favorites — present when favoriteRides is non-empty
    //   2. Main list — all non-favorite, filtered+sorted rides

    private func rideList(snap: RenderSnapshot) -> some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: AppSpacing.md) {

                // ── Favorites card ─────────────────────────────────────────
                if !snap.favoriteRides.isEmpty {
                    rideCard(
                        headerTitle: "Favorites",
                        headerIcon:  "star.fill",
                        headerColor: Color.yellow,
                        rides:       snap.favoriteRides,
                        snap:        snap
                    )
                }

                // ── Main list card ─────────────────────────────────────────
                if !snap.rides.isEmpty {
                    rideCard(
                        headerTitle: nil,
                        headerIcon:  nil,
                        headerColor: nil,
                        rides:       snap.rides,
                        snap:        snap
                    )
                }

                unavailableSections(snap: snap)
            }
            .padding(.horizontal, AppSpacing.screenEdge)
            .padding(.top, AppSpacing.sm)
            .padding(.bottom, AppSpacing.xxxl)
        }
        .scrollDismissesKeyboard(.immediately)
        .refreshable {
            await waitTimeVM.refresh()
            // One extra bulk read, user-initiated and bounded. This is also the
            // only way discovery picks up a rating the guest just submitted on
            // a detail sheet — chosen over refetching on every sheet dismissal,
            // which would fire even when nothing was rated, and over a global
            // event bus, which would be a lot of architecture for one row.
            await refreshCommunityRatings()
        }
    }

    // MARK: - Ride card (shared by flat list sections)
    //
    // Renders a rounded card with an optional labeled header row followed by
    // AttractionRows separated by indented dividers.
    // Used for Favorites and the unsectioned main list.

    @ViewBuilder
    private func rideCard(
        headerTitle: String?,
        headerIcon:  String?,
        headerColor: Color?,
        rides:       [Ride],
        snap:        RenderSnapshot
    ) -> some View {
        VStack(spacing: 0) {

            // Optional section header inside the card
            if let title = headerTitle,
               let icon  = headerIcon,
               let color = headerColor {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: icon)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(color)
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppColor.textPrimary)
                    Spacer()
                    Text("\(rides.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColor.textTertiary)
                        .monospacedDigit()
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.sm)

                Divider()
            }

            ForEach(Array(rides.enumerated()), id: \.element.id) { idx, ride in
                AttractionRow(
                    ride:             ride,
                    liveState:        snap.liveMap[ride.id],
                    isPlanned:        snap.plannedIds.contains(ride.id),
                    isFavorite:       snap.favoriteIds.contains(ride.id),
                    community:        communitySummary(for: ride),
                    onToggleMyDay:    { toggleMyDay(for: ride) },
                    onToggleFavorite: { toggleFavorite(for: ride) }
                )

                if idx < rides.count - 1 {
                    Divider()
                        .padding(.leading, 88)
                }
            }
        }
        .background(AppColor.card)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.lg))
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
    }

    // MARK: - Land grouped list
    //
    // Layout order:
    //   1. Favorites section  (sticky header)
    //   2. Land sections — non-favorite rides only (sticky headers)
    //
    // LazyVStack(pinnedViews: [.sectionHeaders]) makes each land header stick
    // to the top of the scroll view while that land's rows are on screen.
    // Header backgrounds must be opaque (AppColor.background) so rows beneath
    // don't bleed through during the stick phase.

    private func landGroupedList(snap: RenderSnapshot) -> some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: AppSpacing.md, pinnedViews: [.sectionHeaders]) {

                // ── Favorites section ──────────────────────────────────────
                if !snap.favoriteRides.isEmpty {
                    Section {
                        rideCard(
                            headerTitle: nil,
                            headerIcon:  nil,
                            headerColor: nil,
                            rides:       snap.favoriteRides,
                            snap:        snap
                        )
                        .padding(.horizontal, AppSpacing.screenEdge)
                    } header: {
                        AttractionSectionHeader(
                            title:       "Favorites",
                            systemImage: "star.fill",
                            color:       Color.yellow,
                            count:       snap.favoriteRides.count
                        )
                        .padding(.horizontal, AppSpacing.screenEdge)
                        .padding(.vertical, AppSpacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppColor.background)
                    }
                }

                // ── Land sections (non-favorites) ──────────────────────────
                ForEach(snap.sections) { section in
                    Section {
                        VStack(spacing: 0) {
                            ForEach(
                                Array(section.rides.enumerated()),
                                id: \.element.id
                            ) { idx, ride in
                                AttractionRow(
                                    ride:             ride,
                                    liveState:        snap.liveMap[ride.id],
                                    isPlanned:        snap.plannedIds.contains(ride.id),
                                    isFavorite:       snap.favoriteIds.contains(ride.id),
                                    community:        communitySummary(for: ride),
                                    onToggleMyDay:    { toggleMyDay(for: ride) },
                                    onToggleFavorite: { toggleFavorite(for: ride) }
                                )

                                if idx < section.rides.count - 1 {
                                    Divider()
                                        .padding(.leading, 88)
                                }
                            }
                        }
                        .background(AppColor.card)
                        .clipShape(RoundedRectangle(cornerRadius: AppRadius.lg))
                        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
                        .padding(.horizontal, AppSpacing.screenEdge)

                    } header: {
                        LandSectionHeaderView(
                            land:       section.land,
                            openCount:  section.openCount,
                            totalCount: section.rideTotal
                        )
                        .padding(.horizontal, AppSpacing.screenEdge)
                        .padding(.vertical, AppSpacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppColor.background)
                    }
                }

                unavailableSections(snap: snap)
                    .padding(.horizontal, AppSpacing.screenEdge)
            }
            .padding(.bottom, AppSpacing.xxxl)
        }
        .scrollDismissesKeyboard(.immediately)
        .refreshable {
            await waitTimeVM.refresh()
            // One extra bulk read, user-initiated and bounded. This is also the
            // only way discovery picks up a rating the guest just submitted on
            // a detail sheet — chosen over refetching on every sheet dismissal,
            // which would fire even when nothing was rated, and over a global
            // event bus, which would be a lot of architecture for one row.
            await refreshCommunityRatings()
        }
    }

    // MARK: - Temporarily down / refurbishment sections
    //
    // Shown below the available rides. A section with more than
    // AttractionAvailability.collapseThreshold rides starts collapsed to its
    // header and count. Placement is recomputed from live data on every render,
    // so a ride returns to the main list on the next refresh once it operates.

    @ViewBuilder
    private func unavailableSections(snap: RenderSnapshot) -> some View {
        if !snap.downRides.isEmpty {
            unavailableCard(
                title:      "Temporarily down",
                icon:       "exclamationmark.triangle.fill",
                color:      AppColor.warning,
                identifier: "parkio.attractions.section.down",
                rides:      snap.downRides,
                isExpanded: $downExpanded,
                snap:       snap
            )
        }
        if !snap.refurbRides.isEmpty {
            unavailableCard(
                title:      "Closed for refurbishment",
                icon:       "hammer.fill",
                color:      AppColor.textTertiary,
                identifier: "parkio.attractions.section.refurbishment",
                rides:      snap.refurbRides,
                isExpanded: $refurbExpanded,
                snap:       snap
            )
        }
    }

    private func unavailableCard(
        title:      String,
        icon:       String,
        color:      Color,
        identifier: String,
        rides:      [Ride],
        isExpanded: Binding<Bool>,
        snap:       RenderSnapshot
    ) -> some View {
        let collapsible = AttractionAvailability.isCollapsible(count: rides.count)
        let showRows    = !collapsible || isExpanded.wrappedValue

        let header = HStack(spacing: AppSpacing.sm) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(color)
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppColor.textPrimary)
            Spacer()
            Text("\(rides.count)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColor.textTertiary)
                .monospacedDigit()
            if collapsible {
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColor.textTertiary)
                    .rotationEffect(.degrees(showRows ? 180 : 0))
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.sm)
        .contentShape(Rectangle())

        return VStack(spacing: 0) {
            if collapsible {
                Button {
                    withAnimation(AppMotion.quick) { isExpanded.wrappedValue.toggle() }
                    AppHaptic.selection()
                } label: {
                    header
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(title), \(rides.count) attractions")
                .accessibilityValue(showRows ? "Expanded" : "Collapsed")
                .accessibilityHint(showRows ? "Double tap to collapse" : "Double tap to expand")
                .accessibilityAddTraits([.isHeader, .isButton])
            } else {
                header
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(title), \(rides.count) attractions")
                    .accessibilityAddTraits(.isHeader)
            }

            if showRows {
                Divider()
                ForEach(Array(rides.enumerated()), id: \.element.id) { idx, ride in
                    AttractionRow(
                        ride:             ride,
                        liveState:        snap.liveMap[ride.id],
                        isPlanned:        snap.plannedIds.contains(ride.id),
                        isFavorite:       snap.favoriteIds.contains(ride.id),
                        community:        communitySummary(for: ride),
                        onToggleMyDay:    { toggleMyDay(for: ride) },
                        onToggleFavorite: { toggleFavorite(for: ride) }
                    )

                    if idx < rides.count - 1 {
                        Divider()
                            .padding(.leading, 88)
                    }
                }
            }
        }
        .background(AppColor.card)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.lg))
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        .accessibilityIdentifier(identifier)
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: AppSpacing.lg) {
            Image(systemName: searchText.isEmpty ? "ticket.fill" : "magnifyingglass")
                .font(.system(size: 48))
                .foregroundStyle(park.accentColor.opacity(0.25))

            Text(emptyTitle)
                .font(.headline)
                .foregroundStyle(AppColor.textSecondary)

            Text(emptySubtitle)
                .font(.subheadline)
                .foregroundStyle(AppColor.textTertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppSpacing.xl)
        }
        .padding(.top, AppSpacing.xxxl)
        .frame(maxWidth: .infinity)
    }

    // MARK: - My Day toggle

    private func toggleMyDay(for ride: Ride) {
        AppHaptic.medium()
        if myDayStore.containsRide(ride.id) {
            if let item = myDayStore.items.first(where: { $0.rideId == ride.id }) {
                myDayStore.remove(item)
                showToast("Removed from My Day")
            }
        } else {
            myDayStore.addRide(
                rideId: ride.id,
                name:   ride.name,
                land:   ride.land.isEmpty ? nil : ride.land,
                parkId: park.backendId
            )
            showToast("Added to My Day")
        }
    }

    // MARK: - Toast

    private func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(for: .milliseconds(1800))
            toastMessage = nil
        }
    }
}

// MARK: - AttractionSectionHeader
//
// Sticky header used for the Favorites section in byLand mode.
// Mirrors the visual style of LandSectionHeaderView but accepts an icon + color.

private struct AttractionSectionHeader: View {
    let title:       String
    let systemImage: String
    let color:       Color
    let count:       Int

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .foregroundStyle(color)
            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(AppColor.textPrimary)
            Spacer()
            Text("\(count)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColor.textTertiary)
                .monospacedDigit()
        }
    }
}

// MARK: - Land section header

private struct LandSectionHeaderView: View {
    let land:       String
    let openCount:  Int
    let totalCount: Int

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            Text(land)
                .font(.headline.weight(.bold))
                .foregroundStyle(AppColor.textPrimary)

            Spacer()

            Group {
                if openCount == 0 {
                    Text("All closed")
                        .foregroundStyle(AppColor.textTertiary)
                } else if openCount == totalCount {
                    Text("All open")
                        .foregroundStyle(AppColor.success)
                } else {
                    Text("\(openCount) open")
                        .foregroundStyle(AppColor.success)
                }
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, AppSpacing.sm)
            .padding(.vertical, AppSpacing.xxs)
            .background(
                openCount > 0
                    ? AppColor.success.opacity(0.12)
                    : AppColor.skeleton.opacity(0.6)
            )
            .clipShape(Capsule())
        }
    }
}

// MARK: - AttractionRow

private struct AttractionRow: View {

    let ride:             Ride
    let liveState:        LiveRideState?
    let isPlanned:        Bool
    let isFavorite:       Bool
    /// Server-owned Community aggregate, supplied by the list. nil for an
    /// ineligible venue, an unrated one, or when ratings could not be read.
    /// The row NEVER fetches this itself — 42 self-fetching rows would be 42
    /// requests.
    let community:        CommunityRatingSummary?
    let onToggleMyDay:    () -> Void
    let onToggleFavorite: () -> Void

    @State private var showDetail = false
    @Environment(\.modelContext) private var modelContext

    // ── Phase 2: dining rating store for inline rating display ────────────────
    @Environment(DiningRatingStore.self) private var diningRatingStore

    // ── Derived (cheap — all inputs pre-computed by parent) ───────────────────

    /// Type looked up from the static RideMasterData index — O(1), no allocation.
    private var attractionType: AttractionType {
        RideMasterData.typeByStableID[ride.id] ?? .ride
    }

    /// Current dining rating for this venue, or nil if not a dining venue / unrated.
    private var diningRating: DiningRating? {
        guard attractionType.isDining else { return nil }
        return diningRatingStore.rating(for: ride.id)
    }

    /// Compact label text for the dining row secondary line.
    private var diningRatingLabel: String? {
        guard let r = diningRating else { return nil }
        switch r.rating {
        case 5...:   return "Loved it"
        case 4..<5:  return "Great"
        case 3..<4:  return "Good"
        case 2..<3:  return "Just OK"
        default:     return "Wouldn't Return"
        }
    }

    /// Whether the name is drawn in the normal (not dimmed) colour. Dining
    /// venues never have a live wait/status, so a missing live state must not
    /// make them look closed; they are dimmed only on an explicit closed status.
    private var isOpen: Bool {
        if let liveState { return liveState.status.isRideable }
        return attractionType.isDining
    }

    /// Spoken price for a dining row that is showing dollar signs. Nil when
    /// the row is showing a wait, or when the venue has no tier.
    private var diningPriceAccessibilityLabel: String? {
        guard liveState == nil, attractionType.isDining else { return nil }
        return RideMasterData.diningByStableID[ride.id]?.priceTier?.accessibilityLabel
    }

    private var waitText: String? {
        guard let live = liveState else {
            // No live state: show a friendly message based on type instead of "—".
            // A dining venue with no price tier returns nil, so the row renders
            // no price text at all.
            switch attractionType {
            case .characterMeet: return "Times vary"
            case .show:          return "Schedule"
            case .quickService, .snackStand, .tableService, .lounge, .festivalBooth:
                return RideMasterData.diningPriceText(stableID: ride.id)
            default:             return "—"
            }
        }
        if live.status.isRideable {
            guard let mins = live.waitMinutes else {
                // Live data confirms the attraction is open but no wait is posted.
                // Shows/meets use type-aware copy; rides fall through to "Open".
                switch attractionType {
                case .characterMeet: return "Times vary"
                case .show:          return "Schedule"
                default:             return "Open"
                }
            }
            return mins == 0 ? "Walk-on" : "\(mins) min"
        }
        return live.status.shortLabel
    }

    private var waitColor: Color {
        guard let live = liveState else {
            // Dining venues show price-tier text in gold — distinct from the
            // "closed" grey used for attractions with no live data yet.
            if attractionType.isDining { return AppColor.brandGoldDeep }
            return AppColor.textTertiary
        }
        if live.status.isRideable {
            guard let mins = live.waitMinutes else { return AppColor.success }
            return AppColor.waitColor(minutes: mins)
        }
        return AppColor.textTertiary
    }

    private var showTrend: Bool {
        guard let live = liveState else { return false }
        return live.status.isRideable && live.trend != .unknown && live.trend != .stable
    }

    // MARK: - Body

    /// Dining rows carry a check circle beside the row button (a sibling, never
    /// nested inside it) so a tap on the circle never opens the detail sheet.
    var body: some View {
        HStack(spacing: 0) {
            rowButton
            if attractionType.isDining {
                diningCheckButton
            }
        }
    }

    /// One-tap visit, the same circle the detail screen shows. Logs today's
    /// quick visit ("Not specified"); tapping again removes only that visit.
    private var diningCheckButton: some View {
        Button {
            let nowChecked = DiningQuickCheck.toggle(ride, in: modelContext)
            nowChecked ? AppHaptic.success() : AppHaptic.light()
        } label: {
            Image(systemName: ride.isRidden ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(ride.isRidden ? AppColor.success : AppColor.textTertiary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.trailing, AppSpacing.sm)
        .accessibilityLabel(ride.isRidden ? "Visited" : "Not visited")
        .accessibilityHint(
            DiningQuickCheck.isChecked(ride)
                ? "Removes today's check-in"
                : "Logs a visit today"
        )
        .accessibilityIdentifier("parkio.dining.checkButton.\(ride.name)")
    }

    private var rowButton: some View {
        Button {
            showDetail = true
            AppHaptic.light()
        } label: {
            HStack(spacing: 0) {

                // ── Wait badge column (fixed 72 pt) ───────────────────────
                VStack(spacing: 2) {
                    if let waitText {
                        Text(waitText)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(waitColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .accessibilityLabel(diningPriceAccessibilityLabel ?? waitText)
                    }

                    if showTrend, let live = liveState {
                        Image(systemName: live.trend.systemImage)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(
                                live.trend == .rising ? AppColor.error : AppColor.success
                            )
                    }
                }
                .frame(width: 72, alignment: .center)

                // ── Hairline column separator ─────────────────────────────
                Rectangle()
                    .fill(AppColor.skeleton.opacity(0.6))
                    .frame(width: 0.5, height: 36)
                    .padding(.trailing, AppSpacing.md)

                // ── Venue / ride name + secondary info ───────────────────
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: AppSpacing.xs) {
                        Text(ride.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(
                                isOpen ? AppColor.textPrimary : AppColor.textTertiary
                            )
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        // Static Lightning Lane tier — never live availability.
                        if let label = RideMasterData.lightningLaneByStableID[ride.id]?.rowLabel {
                            Text(label)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(AppColor.brandGoldDeep)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(AppColor.brandGold.opacity(0.16), in: Capsule())
                                .fixedSize()
                                .accessibilityLabel("Lightning Lane \(label)")
                                .accessibilityIdentifier("parkio.attraction.lightningLane")
                        }
                    }

                    // ── Phase 2: dining rating row ────────────────────────
                    // Show heart + compact stars + label when dining and rated.
                    // Unrated dining and non-dining rows show the land name.
                    if attractionType.isDining, let r = diningRating {
                        HStack(spacing: AppSpacing.xs) {
                            // Favourite heart
                            if r.isFavorite {
                                Image(systemName: "heart.fill")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(AppColor.error)
                            }
                            // Compact star strip (7 pt)
                            HStack(spacing: 1) {
                                ForEach(1...5, id: \.self) { i in
                                    let symbol = StarSymbol.name(star: i, rating: r.rating)
                                    Image(systemName: symbol)
                                        .font(.system(size: 7, weight: .bold))
                                        .foregroundStyle(
                                            symbol == "star" ? AppColor.skeleton : AppColor.brandGoldDeep
                                        )
                                }
                            }
                            // Rating label
                            if let label = diningRatingLabel {
                                Text(label)
                                    .font(.caption)
                                    .foregroundStyle(AppColor.textTertiary)
                            }
                        }
                    } else {
                        // Default: land name for rides, shows, unrated dining
                        Text(ride.land)
                            .font(.caption)
                            .foregroundStyle(AppColor.textTertiary)
                            .lineLimit(1)
                    }

                    // ── Gate 7: Community rating ──────────────────────────
                    // A third line, dining only, and only when other guests
                    // have actually rated this venue. Deliberately worded
                    // rather than starred: the line above may already be the
                    // guest's own five-star strip, and two star glyphs on one
                    // row would blur two different things.
                    //
                    // Renders nothing for an unrated venue, an ineligible one,
                    // or when the ratings service is unavailable — no
                    // placeholder, no reserved space, never a fabricated 0.0.
                    if attractionType.isDining {
                        CommunityRatingBadge(summary: community)
                    }
                }

                Spacer(minLength: AppSpacing.sm)

                // ── Right accessory: favourite / dining-heart / My Day / chevron ──
                HStack(spacing: AppSpacing.xs) {
                    // Dining-favourite heart (❤️) or ride-favourite star (⭐)
                    if attractionType.isDining {
                        // Heart shown inline in secondary line — nothing extra here
                    } else if isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(Color.yellow)
                    }
                    if isPlanned {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(AppColor.success)
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColor.textTertiary)
                }
                .padding(.trailing, attractionType.isDining ? AppSpacing.xs : AppSpacing.screenEdge)
            }
            .padding(.vertical, AppSpacing.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(
            attractionType.isDining
                ? "parkio.dining.venueRow.\(ride.name)"
                : "parkio.attraction.row"
        )
        .contextMenu {
            // ── Favorites ─────────────────────────────────────────────────
            Section {
                Button {
                    onToggleFavorite()
                } label: {
                    Label(
                        isFavorite ? "Remove from Favorites" : "Add to Favorites",
                        systemImage: isFavorite ? "star.slash.fill" : "star.fill"
                    )
                }
            }
            // ── My Day ────────────────────────────────────────────────────
            Section {
                if isPlanned {
                    Button(role: .destructive) {
                        onToggleMyDay()
                    } label: {
                        Label("Remove from My Day", systemImage: "minus.circle")
                    }
                } else {
                    Button {
                        onToggleMyDay()
                    } label: {
                        Label("Add to My Day", systemImage: "plus.circle.fill")
                    }
                }
            }
            // ── Details ───────────────────────────────────────────────────
            Section {
                Button {
                    showDetail = true
                } label: {
                    Label("View Details", systemImage: "info.circle")
                }
            }
        }
        .sheet(isPresented: $showDetail) {
            RideDetailView(ride: ride)
        }
    }
}

// MARK: - RideStatus short label (file-private)

private extension RideStatus {
    var shortLabel: String {
        switch self {
        case .operating:     return "Open"
        case .down:          return "Down"
        case .closed:        return "Closed"
        case .refurbishment: return "Refurb"
        case .unknown:       return "—"
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview("Attractions list") {
    let schema    = Schema([Ride.self, RideLog.self, WaitTimeCache.self])
    let container = try! ModelContainer(
        for: schema,
        configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    )
    return NavigationStack {
        AttractionsListView(park: .magicKingdom)
            .environment(WaitTimeViewModel(container: container))
            .environment(MyDayStore())
            .environment(DiningRatingStore())
            .modelContainer(container)
    }
}
#endif
