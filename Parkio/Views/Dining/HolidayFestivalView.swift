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

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: AppSpacing.lg, pinnedViews: []) {
                VStack(alignment: .leading, spacing: AppSpacing.sm) {
                    Text("Entertainment")
                        .font(.headline)
                        .foregroundStyle(AppColor.textPrimary)
                        .padding(.horizontal, AppSpacing.screenEdge)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("parkio.festival.holidays.entertainment")

                    ForEach(EpcotHolidayFestival.entertainment) { section in
                        // Re-evaluated every minute so a show flips to "ended"
                        // (and tonight's narrator changes) at Orlando midnight.
                        TimelineView(.everyMinute) { context in
                            HolidayShowCard(section: section, now: now ?? context.date, accent: park.accentColor)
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

                ForEach(EpcotHolidayFestival.areas, id: \.self) { area in
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        Text(area)
                            .font(.headline)
                            .foregroundStyle(AppColor.textPrimary)
                            .padding(.horizontal, AppSpacing.screenEdge)
                            .accessibilityAddTraits(.isHeader)

                        ForEach(EpcotHolidayFestival.booths(in: area)) { booth in
                            HolidayBoothCard(booth: booth, accent: park.accentColor)
                                .padding(.horizontal, AppSpacing.screenEdge)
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
        .accessibilityIdentifier("parkio.festival.holidays.screen")
    }
}

// MARK: - Show card

private struct HolidayShowCard: View {
    let section: HolidayShowSection
    let now: Date
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(section.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColor.textPrimary)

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
                    }
                    Spacer(minLength: 0)
                    if status == .today {
                        statusTag("Tonight", color: accent)
                    } else if status == .ended && !isNarrator {
                        statusTag("Ended", color: AppColor.textTertiary)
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

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(booth.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)
                if let location = booth.location {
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
            }

            ForEach(Array(booth.items.enumerated()), id: \.offset) { index, item in
                Divider()
                HolidayItemRow(item: item, accent: accent)
            }
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Item row

private struct HolidayItemRow: View {
    let item: HolidayFestivalItem
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if item.price.count > 14 {
                // Long prices ("$5.29 (non-alcoholic) or $14.75 (with maple
                // whiskey)") get their own line instead of a squeezed column.
                Text(item.name)
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
            }

            HStack(spacing: 6) {
                Text(item.isDrink ? "Drink" : "Food")
                    .font(.caption2)
                    .foregroundStyle(AppColor.textTertiary)
                if let servedAt = item.servedAt {
                    Text("· \(servedAt)")
                        .font(.caption2)
                        .foregroundStyle(AppColor.textTertiary)
                }
                if item.plantBased {
                    tag("Plant-based", color: .green)
                }
                switch item.alcohol {
                case .always:   tag("21+", color: .red)
                case .optional: tag("21+ option", color: .red)
                case .none:     EmptyView()
                }
            }
        }
        .accessibilityElement(children: .combine)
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
}

#Preview("Dec 26 — Meet Santa") {
    let dec26 = Calendar(identifier: .gregorian).date(
        from: DateComponents(timeZone: TimeZone(identifier: "America/New_York"),
                             year: 2026, month: 12, day: 26, hour: 12)
    )!
    ScrollView {
        VStack(spacing: 12) {
            ForEach(EpcotHolidayFestival.entertainment.suffix(1)) { section in
                HolidayShowCard(section: section, now: dec26, accent: Park.epcot.accentColor)
            }
        }
        .padding()
    }
    .background(AppColor.background)
}
