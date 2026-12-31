// FestivalView.swift — an EPCOT festival's shows and food.
//
// The festival screen (entertainment, then booths grouped by area), plus the
// two ways in: a prominent card on the EPCOT home screen and a smaller link on
// the EPCOT dining list. Everything comes from a `Festival` (Festival.swift):
// a part that isn't loaded is left out, and nothing at all shows between festivals.

import SwiftUI

// MARK: - Home card (EPCOT home screen)

/// The prominent card at the top of the EPCOT home screen. Shows who is on tonight
/// (Orlando time) when the festival has a nightly lineup, and opens the festival
/// screen. Renders nothing once the festival is over.
struct FestivalHomeCard: View {
    let festival: Festival
    /// Pins "today" for previews and tests; nil uses the live date.
    var now: Date? = nil

    private var park: Park { festival.park }

    var body: some View {
        // Re-evaluated every minute so the performer changes (and the card
        // goes away after the last day) at Orlando midnight.
        TimelineView(.everyMinute) { context in
            let date = now ?? context.date
            if festival.isOffered(on: date) { card(on: date) }
        }
    }

    private func card(on date: Date) -> some View {
        NavigationLink {
            FestivalView(festival: festival, now: now)
        } label: {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: festival.symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.2), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(festival.name)
                        .font(.headline)
                        .foregroundStyle(.white)
                    if let tonight = festival.headliner(on: date) {
                        Text(tonight.lineup.homeLabel)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white)
                        Text(tonight.row.text)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                    } else {
                        Text("\(festival.contentsLabel) · \(festival.datesLabel(on: date))")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(AppSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [park.accentFill.mixed(with: .black, by: 0.18), park.accentFill],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: AppRadius.xl)
            )
            .shadow(color: park.accentColor.opacity(0.25), radius: 8, x: 0, y: 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the \(festival.name)")
        .accessibilityIdentifier("parkio.festival.homeCard")
    }
}

// MARK: - Entry row (EPCOT dining list)

/// The smaller link on the EPCOT dining list that opens the festival screen.
/// Renders nothing for a park with no festival on, or before its menu is loaded.
struct FestivalEntryRow: View {
    let park: Park
    var now: Date = Date()

    var body: some View {
        if let festival = Festivals.current(at: park, on: now), festival.hasFood {
            NavigationLink {
                FestivalView(festival: festival)
            } label: {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: festival.symbol)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(park.accentColor)
                    Text("\(festival.name) food & drink")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppColor.decoration)
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.sm)
                .background(park.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, AppSpacing.screenEdge)
                .padding(.vertical, AppSpacing.xs)
                .minimumTapArea()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("parkio.festival.entry")
        }
    }
}

// MARK: - Festival screen

struct FestivalView: View {
    let festival: Festival
    /// Pins "today" for previews and tests; nil uses the live date.
    var now: Date? = nil

    @Environment(FestivalItemJournalStore.self) private var journal
    @Environment(LiveShowtimesModel.self) private var live: LiveShowtimesModel?
    @State private var community = FestivalCommunityRatingsModel()
    @State private var search = ""
    @State private var filters: Set<FestivalFilter> = []
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var park: Park { festival.park }
    private var allItems: [FestivalListItem] { FestivalTracker.allItems(booths: festival.booths) }

    private var matches: [FestivalListItem] {
        FestivalTracker.filter(allItems, search: search, filters: filters, entries: journal.entries)
    }

    /// True when the live list matches at least one festival show or row today.
    private func hasLiveLine(at date: Date) -> Bool {
        let events = live?.events(for: park) ?? []
        guard !events.isEmpty else { return false }
        func matches(_ name: String?) -> Bool {
            LiveShowtimes.lookup(liveName: name, in: events, park: park, now: date) != .noMatch
        }
        return festival.entertainment.contains { section in
            matches(section.liveName) || section.rows.contains { matches($0.liveName) }
        }
    }

    private var isNarrowed: Bool {
        !search.trimmingCharacters(in: .whitespaces).isEmpty || !filters.isEmpty
    }

    var body: some View {
        ScrollView {
            // Everything above the booth list is a plain VStack: the search field
            // must not live inside the LazyVStack, which creates and destroys it
            // as the list's height changes (that loop froze the app).
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                // Quick way to the wished items; only when something is wished.
                FestivalWishListRow(festival: festival)
                    .padding(.horizontal, AppSpacing.screenEdge)

                if festival.hasShows { shows }
                if festival.hasFood { food }
            }
            .padding(.vertical, AppSpacing.md)
            .padding(.bottom, AppSpacing.xxxl)
        }
        .background(AppColor.background.ignoresSafeArea())
        .navigationTitle(festival.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if festival.hasFood {
                ToolbarItem(placement: .topBarTrailing) {
                    FestivalWishListToolbarButton(festival: festival)
                }
            }
        }
        .task { await live?.refresh(park) }
        // One bulk request for every item's Community average; the booth rows show it.
        .task { if festival.hasFood { await community.refresh(festivalID: festival.id) } }
        .accessibilityIdentifier("parkio.festival.screen")
    }

    // MARK: Entertainment

    private var shows: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Entertainment")
                .font(.headline)
                .foregroundStyle(AppColor.textPrimary)
                .padding(.horizontal, AppSpacing.screenEdge)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("parkio.festival.entertainment")

            // Once, under the heading, when any live "Today:" line is showing.
            TimelineView(.everyMinute) { context in
                if hasLiveLine(at: now ?? context.date) {
                    ThemeParksAttribution()
                        .padding(.horizontal, AppSpacing.screenEdge)
                }
            }

            ForEach(festival.entertainment) { section in
                // Re-evaluated every minute so a show flips to "ended"
                // (and tonight's performer changes) at Orlando midnight.
                TimelineView(.everyMinute) { context in
                    FestivalShowCard(festival: festival, section: section, now: now ?? context.date,
                                     accent: park.accentColor, liveEvents: live?.events(for: park) ?? [])
                }
                .padding(.horizontal, AppSpacing.screenEdge)
            }
        }
    }

    // MARK: Food and drink

    @ViewBuilder
    private var food: some View {
        let shown = matches
        let visibleBooths = FestivalTracker.booths(festival.booths, keeping: shown)

        Text("Food & drink")
            .font(.title3.weight(.bold))
            .foregroundStyle(AppColor.textPrimary)
            .padding(.horizontal, AppSpacing.screenEdge)
            .padding(.top, AppSpacing.sm)
            .accessibilityAddTraits(.isHeader)

        if let menuNote = festival.menuNote {
            Text(menuNote)
                .font(.caption)
                .foregroundStyle(AppColor.textSecondary)
                .padding(.horizontal, AppSpacing.screenEdge)
        }

        FestivalBudgetSummaryCard(
            summary: FestivalTracker.summary(of: allItems, entries: journal.entries)
        )
        .padding(.horizontal, AppSpacing.screenEdge)

        searchField
            .padding(.horizontal, AppSpacing.screenEdge)
        filterChips

        if filters.contains(.trail), let trail = festival.trail {
            Text(trail.summary)
                .font(.caption)
                .foregroundStyle(AppColor.textSecondary)
                .padding(.horizontal, AppSpacing.screenEdge)
                .accessibilityIdentifier("parkio.festival.trailNote")
        }

        Text("Showing \(shown.count) of \(allItems.count) items")
            .font(.footnote.weight(.medium))
            .foregroundStyle(AppColor.textSecondary)
            .padding(.horizontal, AppSpacing.screenEdge)
            .accessibilityIdentifier("parkio.festival.showing")

        if shown.isEmpty {
            Text("No items match. Clear the search or a filter to see more.")
                .font(.subheadline)
                .foregroundStyle(AppColor.textSecondary)
                .padding(.horizontal, AppSpacing.screenEdge)
        }

        LazyVStack(alignment: .leading, spacing: AppSpacing.lg) {
            ForEach(festival.areas, id: \.self) { area in
                let areaBooths = visibleBooths.filter { $0.area == area }
                if !areaBooths.isEmpty {
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        Text(area)
                            .font(.headline)
                            .foregroundStyle(AppColor.textPrimary)
                            .padding(.horizontal, AppSpacing.screenEdge)
                            .accessibilityAddTraits(.isHeader)

                        ForEach(areaBooths) { booth in
                            FestivalBoothCard(festival: festival, booth: booth, accent: park.accentColor,
                                              entries: journal.entries, community: community.summaries)
                                .padding(.horizontal, AppSpacing.screenEdge)
                        }
                    }
                }
            }
        }
    }

    // MARK: Search and filters

    private var searchField: some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(AppColor.textTertiary)
            TextField("Search items or booths", text: $search)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .accessibilityIdentifier("parkio.festival.search")
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(AppColor.textTertiary)
                        .minimumTapArea()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, 9)
        .background(AppColor.skeleton.opacity(0.55), in: RoundedRectangle(cornerRadius: AppRadius.md))
    }

    /// Wrapping rows, so every filter (including 21+) is visible without
    /// scrolling sideways.
    private var filterChips: some View {
        // One filter to a line at the accessibility text sizes, so no title is cut.
        LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 280 : 104),
                                     spacing: AppSpacing.sm, alignment: .leading)],
                  alignment: .leading, spacing: AppSpacing.sm) {
            ForEach(festival.filters) { filter in
                let on = filters.contains(filter)
                Button {
                    if on { filters.remove(filter) } else { filters.insert(filter) }
                    AppHaptic.selection()
                } label: {
                    Label(filter.title(at: festival), systemImage: filter.systemImage(at: festival))
                        .font(.caption.weight(.semibold))
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .foregroundStyle(on ? .white : park.accentColor)
                        .background(on ? park.accentFill : park.accentColor.opacity(0.12), in: Capsule())
                        .minimumTapArea()
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("parkio.festival.filter.\(filter.rawValue)")
            }
        }
        .padding(.horizontal, AppSpacing.screenEdge)
    }
}

// MARK: - Show card

private struct FestivalShowCard: View {
    let festival: Festival
    let section: FestivalShowSection
    let now: Date
    let accent: Color
    /// Today's live events for the park; empty when there is no live data.
    var liveEvents: [LiveEvent] = []

    private var park: Park { festival.park }
    private var zone: TimeZone { LiveShowtimes.timeZone(for: park) }

    /// What the live list says about this show (or one of its rows) today.
    private func lookup(row: FestivalShowRow? = nil) -> LiveShowLookup {
        // A performer in a lineup has no show of its own in the feed.
        LiveShowtimes.lookup(liveName: row == nil ? section.liveName : row?.liveName,
                             in: liveEvents, park: park, now: now)
    }

    /// Who is on tonight, for a section with a lineup by date.
    private var tonight: FestivalShowRow? { festival.tonight(in: section, on: now) }

    /// The Add to My Day times: today's live times when there are any, else the guide's.
    private func menuTimes(_ lookup: LiveShowLookup, fallback: [FestivalShowtime]) -> [FestivalShowtime] {
        if case .times(let dates) = lookup { return LiveShowtimes.showtimes(from: dates, zone: zone) }
        return fallback
    }

    @ViewBuilder
    private func todayLine(_ lookup: LiveShowLookup) -> some View {
        if let line = LiveShowtimes.todayLine(lookup, zone: zone) {
            Text(line)
                .font(.caption.weight(.semibold))
                .foregroundStyle(accent)
                .accessibilityIdentifier("parkio.festival.liveToday")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            // The add button goes under the title at the accessibility text sizes: beside it,
            // "Processional" broke in two.
            AdaptiveStack(alignment: .firstTextBaseline, stackedSpacing: AppSpacing.xs) {
                Text(section.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)
                AdaptiveSpacer(minLength: 0)
                // A show whose times are in its description has its add button in
                // the card header.
                FestivalAddShowMenu(
                    festival: festival,
                    title: section.title,
                    times: menuTimes(lookup(), fallback: FestivalShowtimes.showtimes(for: section)),
                    location: section.location,
                    detail: section.detail(performer: tonight),
                    now: now
                )
            }

            todayLine(lookup())

            if let lineup = section.lineup, let tonight {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: "moon.stars.fill")
                        .foregroundStyle(accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lineup.tonightLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppColor.textSecondary)
                        Text(tonight.text)
                            .font(.headline)
                            .foregroundStyle(AppColor.textPrimary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(AppSpacing.sm)
                .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: AppRadius.md))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("parkio.festival.tonight")
            }

            if let intro = section.intro {
                Text(intro)
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
            }

            if let heading = section.rowsHeading {
                Text(heading)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColor.textSecondary)
            }

            ForEach(section.rows) { row in
                Divider()
                let status = row.status(on: now)
                AdaptiveStack(alignment: .top, spacing: AppSpacing.sm, stackedSpacing: AppSpacing.xs) {
                    if row.isPerformer && status == .ended {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(AppColor.textTertiary)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.label)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(status == .ended ? AppColor.textTertiary : AppColor.textPrimary)
                        Text(row.text)
                            .font(.subheadline)
                            .foregroundStyle(status == .ended ? AppColor.textTertiary : AppColor.textSecondary)
                        if status != .ended { todayLine(lookup(row: row)) }
                    }
                    AdaptiveSpacer(minLength: 0)
                    if status == .today {
                        statusTag("Tonight", color: accent)
                    } else if status == .ended && !row.isPerformer {
                        statusTag("Ended", color: AppColor.textTertiary)
                    }
                    if status != .ended {
                        FestivalAddShowMenu(
                            festival: festival,
                            title: row.label,
                            times: menuTimes(lookup(row: row), fallback: FestivalShowtimes.showtimes(for: row)),
                            location: row.location,
                            detail: nil,
                            now: now
                        )
                    }
                }
                .padding(.vertical, status == .today ? 4 : 0)
                .padding(.horizontal, status == .today ? AppSpacing.sm : 0)
                .background(
                    status == .today ? accent.opacity(0.14) : Color.clear,
                    in: RoundedRectangle(cornerRadius: AppRadius.md)
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(accessibilityText(row: row, status: status))
            }

            if let note = section.note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(AppColor.textSecondary)
                    .padding(AppSpacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: AppRadius.md))
            }

            if let queueNote = section.queueNote {
                Label {
                    Text(queueNote)
                        .font(.caption)
                        .foregroundStyle(AppColor.textSecondary)
                } icon: {
                    Image(systemName: "person.3.fill")
                        .font(.caption)
                        .foregroundStyle(accent)
                }
                .padding(AppSpacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: AppRadius.md))
                .accessibilityIdentifier("parkio.festival.queueNote")
            }
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        .accessibilityElement(children: .contain)
    }

    private func accessibilityText(row: FestivalShowRow, status: FestivalShowStatus) -> String {
        let base = "\(row.label), \(row.text)"
        switch status {
        case .today:    return base + ", tonight"
        case .ended:    return base + ", ended"
        case .upcoming: return base
        }
    }

    private func statusTag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(color.opacity(0.14), in: Capsule())
    }
}

// MARK: - Booth card

private struct FestivalBoothCard: View {
    let festival: Festival
    let booth: FestivalBooth
    let accent: Color
    let entries: [String: FestivalItemJournalEntry]
    /// Community average and count per item id; empty when it couldn't be read.
    var community: [String: CommunityRatingSummary] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    // A booth with a country leads with it; the booth name sits below, smaller.
                    // Both wrap at large text sizes — nothing is truncated.
                    if let country = booth.country {
                        Text(country)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(AppColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(booth.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text(booth.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColor.textPrimary)
                    }
                    if let location = booth.locationBelowHeadline {
                        Text(location)
                            .font(.caption)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                    if let note = booth.note {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(AppColor.textSecondary)
                            .padding(.top, 2)
                    }
                    if let trail = festival.trail, trail.redemptionBoothID == booth.id {
                        Text(trail.summary)
                            .font(.caption)
                            .foregroundStyle(AppColor.textSecondary)
                            .padding(.top, 2)
                    }
                }
                Spacer(minLength: 0)
                FestivalAddBoothButton(festival: festival, booth: booth)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(booth.spokenName)

            // Food, Drinks and Drinks with alcohol, from the one shared grouping.
            ForEach(booth.itemsByType) { group in
                FestivalItemGroupHeading(type: group.type)
                    .padding(.top, AppSpacing.xs)
                ForEach(group.items) { item in
                    Divider()
                    NavigationLink {
                        FestivalItemView(festival: festival, booth: booth, item: item, accent: accent)
                    } label: {
                        FestivalItemRow(item: item, trail: festival.trail, accent: accent,
                                       entry: entries[booth.itemID(for: item)] ?? FestivalItemJournalEntry(),
                                       community: community[item.id])
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("parkio.festival.item")
                }
            }
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Dish description

/// A dish's short description under its name on the festival list and wish list rows.
/// Wraps fully; draws nothing when the dish has none.
struct FestivalItemDescription: View {
    let text: String?

    var body: some View {
        if let text, !text.isEmpty {
            Text(text)
                .font(.footnote)
                .foregroundStyle(AppColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Group heading

/// "Food", "Drinks" or "Drinks with alcohol" (with a small 21+ tag), above a
/// booth's items. Shared by the festival list's booth cards and the map's booth sheet.
struct FestivalItemGroupHeading: View {
    let type: FestivalItemType

    var body: some View {
        HStack(spacing: 6) {
            Text(type.title)
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .foregroundStyle(AppColor.textSecondary)
            if type.isTwentyOnePlus {
                Text("21+")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppColor.error)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(AppColor.error.opacity(0.12), in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("parkio.festival.group.\(type.identifier)")
    }
}

// MARK: - Add to My Day

/// Menu of a show's showtimes; picking one puts the show on My Day at that
/// time. Already-added times show a check mark. Only offered while the festival
/// is on (when it is over the items leave Today, see MyDayStore).
struct FestivalAddShowMenu: View {
    let festival: Festival
    let title: String
    let times: [FestivalShowtime]
    let location: String?
    let detail: String?
    let now: Date

    @Environment(MyDayStore.self) private var myDay

    var body: some View {
        if !times.isEmpty, festival.isRunning(on: now) {
            Menu {
                ForEach(times) { time in
                    let key = FestivalShowtimes.showKey(title, time, in: festival)
                    if myDay.containsFestivalItem(key) {
                        Button {
                            myDay.removeFestivalItem(key)
                            AppHaptic.light()
                        } label: {
                            Label("\(time.label) · on My Day", systemImage: "checkmark")
                        }
                    } else {
                        Button(time.label) {
                            myDay.addFestivalItem(
                                FestivalShowtimes.showItem(
                                    title: title,
                                    location: location,
                                    detail: detail ?? festival.name,
                                    time: time, in: festival, on: now
                                ),
                                now: now
                            )
                            AppHaptic.light()
                        }
                    }
                }
            } label: {
                let added = times.contains { myDay.containsFestivalItem(FestivalShowtimes.showKey(title, $0, in: festival)) }
                Image(systemName: added ? "calendar.badge.checkmark" : "calendar.badge.plus")
                    .font(.body.weight(.semibold))
                    .frame(minWidth: 32, minHeight: 32)
                    .minimumTapArea()
            }
            .accessibilityLabel("Add \(title) to My Day")
            .accessibilityHint("Choose a showtime")
            .accessibilityIdentifier("parkio.festival.addShow")
        }
    }
}

/// Puts a food booth on My Day (or takes it off again).
struct FestivalAddBoothButton: View {
    let festival: Festival
    let booth: FestivalBooth
    var now: Date = Date()

    @Environment(MyDayStore.self) private var myDay

    var body: some View {
        if festival.isRunning(on: now) {
            let key = FestivalShowtimes.boothKey(booth, in: festival)
            let added = myDay.containsFestivalItem(key)
            Button {
                if added {
                    myDay.removeFestivalItem(key)
                } else {
                    myDay.addFestivalItem(FestivalShowtimes.boothItem(booth, in: festival), now: now)
                }
                AppHaptic.light()
            } label: {
                Image(systemName: added ? "checkmark.circle.fill" : "plus.circle")
                    .font(.title3)
                    .frame(minWidth: 32, minHeight: 32)
                    .minimumTapArea()
            }
            .buttonStyle(.plain)
            .foregroundStyle(added ? AppColor.success : Color.accentColor)
            .accessibilityLabel(added ? "\(booth.name) is on My Day" : "Add \(booth.name) to My Day")
            .accessibilityIdentifier("parkio.festival.addBooth")
        }
    }
}

// MARK: - Budget summary

/// Counts and totals for the guest's lists, using each item's lower price.
private struct FestivalBudgetSummaryCard: View {
    let summary: FestivalBudgetSummary

    private var note: String {
        let lower = "Totals use the lower price where an item has two."
        switch summary.unpriced {
        case 0:  return lower
        case 1:  return lower + " 1 item has no published price yet and isn't in the totals."
        default: return lower + " \(summary.unpriced) items have no published price yet and aren't in the totals."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Budget")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColor.textPrimary)
            row("Wished", summary.wished, "wished")
            row("Tasted", summary.tasted, "tasted")
            row("Favorites", summary.favorites, "favorites")
            row("Wishes remaining", summary.wishesRemaining, "remaining")
            Divider()
            row("All items", summary.all, "all")
            Text(note)
                .font(.caption2)
                .foregroundStyle(AppColor.textTertiary)
                .accessibilityIdentifier("parkio.festival.budget.note")
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("parkio.festival.budget")
    }

    private func row(_ title: String, _ line: FestivalBudgetLine, _ id: String) -> some View {
        AdaptiveStack(stackedSpacing: 0) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(AppColor.textPrimary)
            AdaptiveSpacer()
            Text("\(line.count) · \(FestivalTracker.formatted(line.total))")
                .font(.subheadline.weight(.medium).monospacedDigit())
                .foregroundStyle(AppColor.textPrimary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("parkio.festival.budget.\(id)")
    }
}

// MARK: - Item row

private struct FestivalItemRow: View {
    let item: FestivalItem
    let trail: FestivalTrail?
    let accent: Color
    let entry: FestivalItemJournalEntry
    /// The Community average for this item, when the server has one.
    var community: CommunityRatingSummary? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // A long price, or any price at accessibility text sizes, goes on its own line
            // under the name so the name keeps the full width.
            if item.price.count > 14 || dynamicTypeSize.isAccessibilitySize {
                // Long prices ("$5.29 (non-alcoholic) or $14.75 (with maple
                // whiskey)") get their own line instead of a squeezed column.
                Text(item.name)
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // Name, then the description, then the long price.
                FestivalItemDescription(text: item.description)
                Text(item.price)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                    Text(item.name)
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(item.price)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppColor.textPrimary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: true, vertical: false)
                }
                // The way a printed menu lists a dish: what is in it, under the name.
                FestivalItemDescription(text: item.description)
            }

            HStack(spacing: 6) {
                FlowRow(spacing: 6) {
                    if let servedAt = item.servedAt {
                        Text(servedAt)
                            .font(.caption2)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                    if item.plantBased {
                        tag("Plant-based", color: AppColor.success)
                    }
                    if item.onTrail, let trail {
                        tag(trail.mark, color: AppColor.brown)
                            .accessibilityLabel(trail.spokenMark)
                    }
                    switch item.alcohol {
                    case .always:   tag("21+", color: AppColor.error)
                    case .optional: tag("21+ option", color: AppColor.error)
                    case .none:     EmptyView()
                    }
                }
                Spacer(minLength: 0)
                // The guest's own state for this item.
                if entry.wished   { Image(systemName: "bookmark.fill").foregroundStyle(accent) }
                if entry.tasted   { Image(systemName: "checkmark.circle.fill").foregroundStyle(AppColor.success) }
                if entry.favorite { Image(systemName: "heart.fill").foregroundStyle(AppColor.pink) }
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppColor.decoration)
            }
            .font(.footnote)

            // "Community 4.5 · 12 ratings" — nothing at all for an unrated item.
            CommunityRatingBadge(summary: community)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [item.name]
        if let description = item.description { parts.append(description) }
        parts.append(item.price)
        if entry.wished { parts.append("wished") }
        if entry.tasted { parts.append("tasted") }
        if entry.favorite { parts.append("favorite") }
        if item.onTrail, let trail { parts.append("\(trail.name) item") }
        if let spoken = CommunityDiscoverySummary.accessibilityLabel(for: community) { parts.append(spoken) }
        return parts.joined(separator: ", ")
    }

    private func tag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(color.opacity(0.12), in: Capsule())
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Sample festival, Dec 26") {
    let dec26 = Festival.orlando.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 12))
    NavigationStack {
        FestivalView(festival: .sample, now: dec26)
    }
    .environment(MyDayStore())
    .environment(FestivalItemJournalStore())
}
#endif
