// HolidayFestivalView.swift — EPCOT Festival of the Holidays shows and food.
//
// The festival screen (entertainment, then booths grouped by area), plus the
// two ways in: a prominent card on the EPCOT home screen and a smaller link on
// the EPCOT dining list. Everything is only offered through December 30, 2026
// (EpcotHolidayFestival.isActive).

import SwiftUI

// MARK: - Home card (EPCOT home screen)

/// The prominent card at the top of the EPCOT home screen. Shows tonight's
/// Candlelight Processional narrator (Orlando time) and opens the festival
/// screen. Renders nothing outside EPCOT or after December 30, 2026.
struct HolidayFestivalHomeCard: View {
    let park: Park
    /// Pins "today" for previews and tests; nil uses the live date.
    var now: Date? = nil

    var body: some View {
        if park == .epcot {
            // Re-evaluated every minute so the narrator changes (and the card
            // goes away after Dec 30) at Orlando midnight.
            TimelineView(.everyMinute) { context in
                let date = now ?? context.date
                if EpcotHolidayFestival.isActive(on: date) {
                    card(narrator: EpcotHolidayFestival.tonightsNarrator(on: date))
                }
            }
        }
    }

    private func card(narrator: HolidayShowRow?) -> some View {
        NavigationLink {
            HolidayFestivalView(park: park, now: now)
        } label: {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: "snowflake")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.2), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text("Festival of the Holidays")
                        .font(.headline)
                        .foregroundStyle(.white)
                    if let narrator {
                        Text("Tonight's Candlelight narrator")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
                        Text(narrator.text)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                    } else {
                        Text("Shows, food & drink · through Dec 30")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.85))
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
                    colors: [park.accentColor, park.accentColor.opacity(0.72)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: AppRadius.xl)
            )
            .shadow(color: park.accentColor.opacity(0.25), radius: 8, x: 0, y: 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the Festival of the Holidays shows and food")
        .accessibilityIdentifier("parkio.festival.holidays.homeCard")
    }
}

// MARK: - Entry row (EPCOT dining list)

/// The smaller link on the EPCOT dining list that opens the festival screen.
/// Renders nothing outside EPCOT or after the festival ends.
struct HolidayFestivalEntryRow: View {
    let park: Park
    var now: Date = Date()

    var body: some View {
        if park == .epcot, EpcotHolidayFestival.isActive(on: now) {
            NavigationLink {
                HolidayFestivalView(park: park)
            } label: {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: "snowflake")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(park.accentColor)
                    Text("Festival of the Holidays food & drink")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppColor.textTertiary)
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.sm)
                .background(park.accentColor.opacity(0.10), in: Capsule())
                .padding(.horizontal, AppSpacing.screenEdge)
                .padding(.vertical, AppSpacing.xs)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("parkio.festival.holidays.entry")
        }
    }
}

// MARK: - Festival screen

struct HolidayFestivalView: View {
    let park: Park
    /// Pins "today" for previews and tests; nil uses the live date.
    var now: Date? = nil

    @Environment(FestivalItemJournalStore.self) private var journal
    @Environment(LiveShowtimesModel.self) private var live: LiveShowtimesModel?
    @State private var community = FestivalCommunityRatingsModel()
    @State private var search = ""
    @State private var filters: Set<HolidayFestivalFilter> = []

    private var allItems: [FestivalListItem] { HolidayFestivalTracker.allItems() }

    private var matches: [FestivalListItem] {
        HolidayFestivalTracker.filter(allItems, search: search, filters: filters, entries: journal.entries)
    }

    /// True when the live list matches at least one festival show or row today.
    private func hasLiveLine(at date: Date) -> Bool {
        let events = live?.events(for: park) ?? []
        guard !events.isEmpty else { return false }
        func matches(_ name: String?) -> Bool {
            LiveShowtimes.lookup(liveName: name, in: events, park: park, now: date) != .noMatch
        }
        return EpcotHolidayFestival.entertainment.contains { section in
            matches(LiveShowtimes.festivalLiveName(section: section.title))
                || section.rows.contains { matches(LiveShowtimes.festivalLiveName(section: section.title, row: $0.label)) }
        }
    }

    private var isNarrowed: Bool {
        !search.trimmingCharacters(in: .whitespaces).isEmpty || !filters.isEmpty
    }

    var body: some View {
        let shown = matches
        let visibleBooths = HolidayFestivalTracker.booths(EpcotHolidayFestival.booths, keeping: shown)
        ScrollView {
            // Everything above the booth list is a plain VStack: the search field
            // must not live inside the LazyVStack, which creates and destroys it
            // as the list's height changes (that loop froze the app).
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                // Quick way to the wished items; only when something is wished.
                HolidayFestivalWishListRow(park: park)
                    .padding(.horizontal, AppSpacing.screenEdge)

                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    Text("Entertainment")
                        .font(.headline)
                        .foregroundStyle(AppColor.textPrimary)
                        .padding(.horizontal, AppSpacing.screenEdge)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("parkio.festival.holidays.entertainment")

                    // Once, under the heading, when any live "Today:" line is showing.
                    TimelineView(.everyMinute) { context in
                        if hasLiveLine(at: now ?? context.date) {
                            ThemeParksAttribution()
                                .padding(.horizontal, AppSpacing.screenEdge)
                        }
                    }

                    ForEach(EpcotHolidayFestival.entertainment) { section in
                        // Re-evaluated every minute so a show flips to "ended"
                        // (and tonight's narrator changes) at Orlando midnight.
                        TimelineView(.everyMinute) { context in
                            HolidayShowCard(section: section, now: now ?? context.date, accent: park.accentColor,
                                            liveEvents: live?.events(for: park) ?? [], park: park)
                        }
                        .padding(.horizontal, AppSpacing.screenEdge)
                    }

                }

                Text("Food & drink")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AppColor.textPrimary)
                    .padding(.horizontal, AppSpacing.screenEdge)
                    .padding(.top, AppSpacing.sm)
                    .accessibilityAddTraits(.isHeader)

                Text("Menus and prices are from WDW News Today's guide to all food and beverages at the 2026 EPCOT Festival of the Holidays, and can change. Where an item has two prices, they are small/large for beer and cider; otherwise non-alcoholic/spirited.")
                    .font(.caption)
                    .foregroundStyle(AppColor.textSecondary)
                    .padding(.horizontal, AppSpacing.screenEdge)

                HolidayBudgetSummaryCard(
                    summary: HolidayFestivalTracker.summary(of: allItems, entries: journal.entries)
                )
                .padding(.horizontal, AppSpacing.screenEdge)

                searchField
                    .padding(.horizontal, AppSpacing.screenEdge)
                filterChips

                if filters.contains(.cookieStroll) {
                    Text(EpcotHolidayFestival.cookieStrollSummary)
                        .font(.caption)
                        .foregroundStyle(AppColor.textSecondary)
                        .padding(.horizontal, AppSpacing.screenEdge)
                        .accessibilityIdentifier("parkio.festival.holidays.cookieStrollNote")
                }

                Text("Showing \(shown.count) of \(allItems.count) items")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AppColor.textSecondary)
                    .padding(.horizontal, AppSpacing.screenEdge)
                    .accessibilityIdentifier("parkio.festival.holidays.showing")

                if shown.isEmpty {
                    Text("No items match. Clear the search or a filter to see more.")
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                        .padding(.horizontal, AppSpacing.screenEdge)
                }

                LazyVStack(alignment: .leading, spacing: AppSpacing.lg) {
                    ForEach(EpcotHolidayFestival.areas, id: \.self) { area in
                        let areaBooths = visibleBooths.filter { $0.area == area }
                        if !areaBooths.isEmpty {
                            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                                Text(area)
                                    .font(.headline)
                                    .foregroundStyle(AppColor.textPrimary)
                                    .padding(.horizontal, AppSpacing.screenEdge)
                                    .accessibilityAddTraits(.isHeader)

                                ForEach(areaBooths) { booth in
                                    HolidayBoothCard(booth: booth, accent: park.accentColor, entries: journal.entries,
                                                 community: community.summaries)
                                        .padding(.horizontal, AppSpacing.screenEdge)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.vertical, AppSpacing.md)
            .padding(.bottom, AppSpacing.xxxl)
        }
        .background(AppColor.background.ignoresSafeArea())
        .navigationTitle("Festival of the Holidays")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HolidayFestivalWishListToolbarButton(park: park)
            }
        }
        .task { await live?.refresh(park) }
        // One bulk request for every item's Community average; the booth rows show it.
        .task { await community.refresh() }
        .accessibilityIdentifier("parkio.festival.holidays.screen")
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
                .accessibilityIdentifier("parkio.festival.holidays.search")
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(AppColor.textTertiary)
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
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: AppSpacing.sm, alignment: .leading)],
                  alignment: .leading, spacing: AppSpacing.sm) {
            ForEach(HolidayFestivalFilter.allCases) { filter in
                let on = filters.contains(filter)
                Button {
                    if on { filters.remove(filter) } else { filters.insert(filter) }
                    AppHaptic.selection()
                } label: {
                    Label(filter.title, systemImage: filter.systemImage)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .foregroundStyle(on ? .white : park.accentColor)
                        .background(on ? park.accentColor : park.accentColor.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("parkio.festival.holidays.filter.\(filter.rawValue)")
            }
        }
        .padding(.horizontal, AppSpacing.screenEdge)
    }
}

// MARK: - Show card

private struct HolidayShowCard: View {
    let section: HolidayShowSection
    let now: Date
    let accent: Color
    /// Today's live events for the park; empty when there is no live data.
    var liveEvents: [LiveEvent] = []
    var park: Park = .epcot

    private var zone: TimeZone { LiveShowtimes.timeZone(for: park) }

    /// What the live list says about this show (or one of its rows) today.
    private func lookup(row: HolidayShowRow? = nil) -> LiveShowLookup {
        LiveShowtimes.lookup(
            liveName: LiveShowtimes.festivalLiveName(section: section.title, row: row?.label),
            in: liveEvents, park: park, now: now
        )
    }

    /// The Add to My Day times: today's live times when there are any, else the guide's.
    private func menuTimes(_ lookup: LiveShowLookup, fallback: [HolidayShowtime]) -> [HolidayShowtime] {
        if case .times(let dates) = lookup { return LiveShowtimes.showtimes(from: dates, zone: zone) }
        return fallback
    }

    @ViewBuilder
    private func todayLine(_ lookup: LiveShowLookup) -> some View {
        if let line = LiveShowtimes.todayLine(lookup, zone: zone) {
            Text(line)
                .font(.caption.weight(.semibold))
                .foregroundStyle(accent)
                .accessibilityIdentifier("parkio.festival.holidays.liveToday")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(section.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)
                Spacer(minLength: 0)
                // Candlelight, JOYFUL! and the Carolers list their times in the
                // description, so their add button sits in the card header.
                HolidayAddShowMenu(
                    title: section.title,
                    times: menuTimes(lookup(), fallback: EpcotHolidayShowtimes.showtimes(for: section)),
                    detail: section.title == EpcotHolidayFestival.candlelightTitle
                        ? EpcotHolidayFestival.tonightsNarrator(on: now).map { "Narrator: \($0.text)" }
                        : nil,
                    now: now
                )
            }

            todayLine(lookup())

            if section.title == EpcotHolidayFestival.candlelightTitle,
               let narrator = EpcotHolidayFestival.tonightsNarrator(on: now) {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: "moon.stars.fill")
                        .foregroundStyle(accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tonight's narrator")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppColor.textSecondary)
                        Text(narrator.text)
                            .font(.headline)
                            .foregroundStyle(AppColor.textPrimary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(AppSpacing.sm)
                .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: AppRadius.md))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("parkio.festival.holidays.tonights-narrator")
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
                let status = EpcotHolidayFestival.status(of: row, on: now)
                let isNarrator = EpcotHolidayFestival.isNarratorRow(row)
                HStack(alignment: .top, spacing: AppSpacing.sm) {
                    if isNarrator && status == .ended {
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
                    Spacer(minLength: 0)
                    if status == .today {
                        statusTag("Tonight", color: accent)
                    } else if status == .ended && !isNarrator {
                        statusTag("Ended", color: AppColor.textTertiary)
                    }
                    if status != .ended {
                        HolidayAddShowMenu(
                            title: row.label,
                            times: menuTimes(lookup(row: row), fallback: EpcotHolidayShowtimes.showtimes(for: row)),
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
                .accessibilityIdentifier("parkio.festival.holidays.queueNote")
            }
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        .accessibilityElement(children: .contain)
    }

    private func accessibilityText(row: HolidayShowRow, status: HolidayShowStatus) -> String {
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

private struct HolidayBoothCard: View {
    let booth: HolidayFestivalBooth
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
                    if booth.name == EpcotHolidayFestival.cookieStrollRedemptionBooth {
                        Text(EpcotHolidayFestival.cookieStrollSummary)
                            .font(.caption)
                            .foregroundStyle(AppColor.textSecondary)
                            .padding(.top, 2)
                    }
                }
                Spacer(minLength: 0)
                HolidayAddBoothButton(booth: booth)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(booth.spokenName)

            // Food, Drinks and Drinks with alcohol, from the one shared grouping.
            ForEach(booth.itemsByType) { group in
                HolidayItemGroupHeading(type: group.type)
                    .padding(.top, AppSpacing.xs)
                ForEach(group.items) { item in
                    Divider()
                    NavigationLink {
                        HolidayFestivalItemView(booth: booth, item: item, accent: accent)
                    } label: {
                        HolidayItemRow(item: item, accent: accent,
                                       entry: entries[booth.itemID(for: item)] ?? FestivalItemJournalEntry(),
                                       community: community[item.id])
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("parkio.festival.holidays.item")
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
struct HolidayItemDescription: View {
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
struct HolidayItemGroupHeading: View {
    let type: HolidayFestivalItemType

    var body: some View {
        HStack(spacing: 6) {
            Text(type.title)
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .foregroundStyle(AppColor.textSecondary)
            if type.isTwentyOnePlus {
                Text("21+")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.red)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Color.red.opacity(0.12), in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("parkio.festival.group.\(type.identifier)")
    }
}

// MARK: - Add to My Day

/// Menu of a show's showtimes; picking one puts the show on My Day at that
/// time. Already-added times show a check mark. Hidden once the festival is
/// over (and the items themselves leave My Day, see MyDayStore).
struct HolidayAddShowMenu: View {
    let title: String
    let times: [HolidayShowtime]
    let detail: String?
    let now: Date

    @Environment(MyDayStore.self) private var myDay

    var body: some View {
        if !times.isEmpty, EpcotHolidayFestival.isActive(on: now) {
            Menu {
                ForEach(times) { time in
                    let key = EpcotHolidayShowtimes.showKey(title, time)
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
                                EpcotHolidayShowtimes.showItem(
                                    title: title,
                                    location: EpcotHolidayShowtimes.location(forShowTitled: title),
                                    detail: detail ?? EpcotHolidayShowtimes.festivalLand,
                                    time: time, on: now
                                ),
                                now: now
                            )
                            AppHaptic.light()
                        }
                    }
                }
            } label: {
                let added = times.contains { myDay.containsFestivalItem(EpcotHolidayShowtimes.showKey(title, $0)) }
                Image(systemName: added ? "calendar.badge.checkmark" : "calendar.badge.plus")
                    .font(.body.weight(.semibold))
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Add \(title) to My Day")
            .accessibilityHint("Choose a showtime")
            .accessibilityIdentifier("parkio.festival.holidays.addShow")
        }
    }
}

/// Puts a food booth on My Day (or takes it off again).
struct HolidayAddBoothButton: View {
    let booth: HolidayFestivalBooth
    var now: Date = Date()

    @Environment(MyDayStore.self) private var myDay

    var body: some View {
        if EpcotHolidayFestival.isActive(on: now) {
            let key = EpcotHolidayShowtimes.boothKey(booth)
            let added = myDay.containsFestivalItem(key)
            Button {
                if added {
                    myDay.removeFestivalItem(key)
                } else {
                    myDay.addFestivalItem(EpcotHolidayShowtimes.boothItem(booth), now: now)
                }
                AppHaptic.light()
            } label: {
                Image(systemName: added ? "checkmark.circle.fill" : "plus.circle")
                    .font(.title3)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(added ? Color.green : Color.accentColor)
            .accessibilityLabel(added ? "\(booth.name) is on My Day" : "Add \(booth.name) to My Day")
            .accessibilityIdentifier("parkio.festival.holidays.addBooth")
        }
    }
}

// MARK: - Budget summary

/// Counts and totals for the guest's lists, using each item's lower price.
private struct HolidayBudgetSummaryCard: View {
    let summary: FestivalBudgetSummary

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
            Text("Totals use the lower price where an item has two.")
                .font(.caption2)
                .foregroundStyle(AppColor.textTertiary)
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("parkio.festival.holidays.budget")
    }

    private func row(_ title: String, _ line: FestivalBudgetLine, _ id: String) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(AppColor.textPrimary)
            Spacer()
            Text("\(line.count) · \(HolidayFestivalTracker.formatted(line.total))")
                .font(.subheadline.weight(.medium).monospacedDigit())
                .foregroundStyle(AppColor.textPrimary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("parkio.festival.holidays.budget.\(id)")
    }
}

// MARK: - Item row

private struct HolidayItemRow: View {
    let item: HolidayFestivalItem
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
                HolidayItemDescription(text: item.description)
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
                HolidayItemDescription(text: item.description)
            }

            HStack(spacing: 6) {
                if let servedAt = item.servedAt {
                    Text(servedAt)
                        .font(.caption2)
                        .foregroundStyle(AppColor.textTertiary)
                }
                if item.plantBased {
                    tag("Plant-based", color: .green)
                }
                if item.cookieStroll {
                    tag("🍪", color: .brown)
                        .accessibilityLabel("Holiday Cookie Stroll item")
                }
                switch item.alcohol {
                case .always:   tag("21+", color: .red)
                case .optional: tag("21+ option", color: .red)
                case .none:     EmptyView()
                }
                Spacer(minLength: 0)
                // The guest's own state for this item.
                if entry.wished   { Image(systemName: "bookmark.fill").foregroundStyle(accent) }
                if entry.tasted   { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                if entry.favorite { Image(systemName: "heart.fill").foregroundStyle(.pink) }
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppColor.textTertiary)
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
        if item.cookieStroll { parts.append("Cookie Stroll item") }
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

// MARK: - Previews (pinned dates)

#Preview("Dec 26 — Santa and Lion Dancer ended") {
    NavigationStack {
        HolidayFestivalView(
            park: .epcot,
            now: Calendar(identifier: .gregorian).date(
                from: DateComponents(timeZone: TimeZone(identifier: "America/New_York"),
                                     year: 2026, month: 12, day: 26, hour: 12)
            )
        )
    }
    .environment(MyDayStore())
    .environment(FestivalItemJournalStore())
}

#Preview("Dec 26 — Meet Santa") {
    let dec26 = Calendar(identifier: .gregorian).date(
        from: DateComponents(timeZone: TimeZone(identifier: "America/New_York"),
                             year: 2026, month: 12, day: 26, hour: 12)
    )!
    ScrollView {
        VStack(spacing: 12) {
            ForEach(EpcotHolidayFestival.entertainment.filter { $0.title == "Meet Santa" }) { section in
                HolidayShowCard(section: section, now: dec26, accent: Park.epcot.accentColor)
            }
        }
        .padding()
    }
    .background(AppColor.background)
    .environment(MyDayStore())
}
