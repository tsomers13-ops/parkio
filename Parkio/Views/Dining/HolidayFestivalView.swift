// HolidayFestivalView.swift — EPCOT Festival of the Holidays food and drink.
//
// A separate list of festival booths grouped by area, with every item's price
// and its plant-based / 21+ tags. It is reached from the EPCOT dining list
// and is only offered through December 30, 2026 (EpcotHolidayFestival.isActive).

import SwiftUI

// MARK: - Entry row (EPCOT dining list)

/// The row on the EPCOT dining list that opens the festival menu. Renders
/// nothing outside EPCOT or after the festival ends.
struct HolidayFestivalEntryRow: View {
    let park: Park
    var now: Date = Date()

    var body: some View {
        if park == .epcot, EpcotHolidayFestival.isActive(on: now) {
            NavigationLink {
                HolidayFestivalView(park: park)
            } label: {
                HStack(spacing: AppSpacing.md) {
                    Image(systemName: "snowflake")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(park.accentColor)
                        .frame(width: 36, height: 36)
                        .background(park.accentColor.opacity(0.12), in: Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Festival of the Holidays")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColor.textPrimary)
                        Text("Food & drink at \(EpcotHolidayFestival.booths.count) booths · through Dec 30")
                            .font(.caption)
                            .foregroundStyle(AppColor.textSecondary)
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColor.textTertiary)
                }
                .padding(AppSpacing.md)
                .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
                .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
                .padding(.horizontal, AppSpacing.screenEdge)
                .padding(.vertical, AppSpacing.sm)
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

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: AppSpacing.lg, pinnedViews: []) {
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
