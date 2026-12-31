// FestivalWishListView.swift — every festival item marked Wished, in one
// place, plus the three ways into it (festival toolbar, a row at the top of the
// festival screen, and a link under the card on the EPCOT home screen).
// It reads and writes the same FestivalItemJournalStore, keyed by item id.

import SwiftUI

// MARK: - Screen

struct FestivalWishListView: View {
    let festival: Festival

    @Environment(FestivalItemJournalStore.self) private var journal
    @State private var hideTasted = false

    private var summary: (wished: Int, tasted: Int, toGo: Double) {
        FestivalTracker.wishSummary(in: festival, entries: journal.entries)
    }

    var body: some View {
        let booths = FestivalTracker.wishList(in: festival, entries: journal.entries, hideTasted: hideTasted)
        let totals = summary
        List {
            if totals.wished == 0 {
                Section {
                    Text("Tap the bookmark on any festival item to add it here.")
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                        .accessibilityIdentifier("parkio.festival.wishlist.empty")
                }
                .listRowBackground(AppColor.card)
            } else {
                Section {
                    Text("\(totals.wished) wished · \(totals.tasted) tasted · \(FestivalTracker.formatted(totals.toGo)) to go")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                        .accessibilityIdentifier("parkio.festival.wishlist.summary")
                    Toggle("Hide tasted", isOn: $hideTasted)
                        .accessibilityIdentifier("parkio.festival.wishlist.hideTasted")
                }
                .listRowBackground(AppColor.card)
                if booths.isEmpty {
                    Section {
                        Text("Everything on your wish list is tasted.")
                            .font(.subheadline)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                    .listRowBackground(AppColor.card)
                }
            }

            ForEach(booths) { booth in
                Section {
                    ForEach(booth.items) { item in
                        WishRow(festival: festival, booth: booth, item: item, entry: journal.entry(for: item.id), accent: festival.park.accentColor,
                                onTasted: { journal.toggleTasted(item.id) })
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    journal.setWished(false, for: item.id)
                                } label: {
                                    Label("Remove", systemImage: "bookmark.slash")
                                }
                            }
                            .listRowBackground(AppColor.card)
                    }
                } header: {
                    WishBoothHeader(festival: festival, booth: booth)
                }
            }
        }
        // The page and card colours of the rest of the app, not the system list's.
        .scrollContentBackground(.hidden)
        .background(AppColor.background.ignoresSafeArea())
        .navigationTitle("My wish list")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("parkio.festival.wishlist.screen")
    }
}

private struct WishBoothHeader: View {
    let festival: Festival
    let booth: FestivalBooth

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                if let country = booth.country {
                    Text(country)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppColor.textPrimary)
                        .textCase(nil)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(booth.name)
                        .font(.caption)
                        .foregroundStyle(AppColor.textSecondary)
                        .textCase(nil)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(booth.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                        .textCase(nil)
                }
                if let location = booth.locationBelowHeadline {
                    Text(location)
                        .font(.caption)
                        .foregroundStyle(AppColor.textSecondary)
                        .textCase(nil)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(booth.spokenName)
            Spacer(minLength: 0)
            FestivalAddBoothButton(festival: festival, booth: booth)
        }
    }
}

private struct WishRow: View {
    let festival: Festival
    let booth: FestivalBooth
    let item: FestivalItem
    let entry: FestivalItemJournalEntry
    let accent: Color
    let onTasted: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isLargeText: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        if isLargeText {
            // Beside the check mark the text had half the row, and "Enchanted" broke in two.
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                link
                tastedButton
            }
        } else {
            HStack(spacing: AppSpacing.sm) {
                tastedButton
                link
            }
        }
    }

    private var tastedButton: some View {
        Button {
            onTasted()
            AppHaptic.light()
        } label: {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: entry.tasted ? "checkmark.circle.fill" : "checkmark.circle")
                    .font(.title3)
                    .accessibilityHidden(true)   // the symbol's own "Selected" must not be spoken
                // Under the dish it needs its word; beside it the check mark is enough.
                if isLargeText { Text("Tasted").font(.subheadline) }
            }
            .foregroundStyle(entry.tasted ? AppColor.success : AppColor.textTertiary)
            .frame(minWidth: 36, minHeight: 36)
            .minimumTapArea()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tasted, \(item.name)")
        .accessibilityValue(entry.tasted ? "on" : "off")
        .accessibilityAddTraits([.isButton, .isToggle])
        .accessibilityIdentifier("parkio.festival.wishlist.tasted")
    }

    private var link: some View {
        NavigationLink {
            FestivalItemView(festival: festival, booth: booth, item: item, accent: accent)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                if item.price.count > 14 || isLargeText {
                    // A long price ("$5.29 (non-alcoholic) or $14.75 (with maple
                    // whiskey)") gets its own line instead of a squeezed column.
                    Text(item.name)
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    FestivalItemDescription(text: item.description)
                    Text(item.price)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(alignment: .firstTextBaseline) {
                        Text(item.name)
                            .font(.subheadline)
                            .foregroundStyle(AppColor.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(item.price)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColor.textPrimary)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    FestivalItemDescription(text: item.description)
                }
                FlowRow(spacing: 6) {
                    if item.plantBased { tag("Plant-based", AppColor.success) }
                    if item.onTrail, let trail = festival.trail { tag(trail.mark, AppColor.brown) }
                    switch item.alcohol {
                    case .always:   tag("21+", AppColor.error)
                    case .optional: tag("21+ option", AppColor.error)
                    case .none:     EmptyView()
                    }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel([item.name, item.description, item.price].compactMap { $0 }.joined(separator: ", "))
        }
        .accessibilityIdentifier("parkio.festival.wishlist.row")
    }

    private func tag(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(color.opacity(0.12), in: Capsule())
    }
}

// MARK: - Ways in

/// The compact row at the very top of the festival screen. Only shown when
/// something is wished.
struct FestivalWishListRow: View {
    let festival: Festival

    @Environment(FestivalItemJournalStore.self) private var journal

    var body: some View {
        let totals = FestivalTracker.wishSummary(in: festival, entries: journal.entries)
        if totals.wished > 0 {
            NavigationLink {
                FestivalWishListView(festival: festival)
            } label: {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: "bookmark.fill")
                        .foregroundStyle(festival.park.accentColor)
                    Text("My wish list · \(totals.wished) item\(totals.wished == 1 ? "" : "s") · \(totals.tasted) tasted")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColor.decoration)
                }
                .padding(AppSpacing.md)
                .background(festival.park.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: AppRadius.lg))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("parkio.festival.wishListRow")
        }
    }
}

/// The festival screen's toolbar button: always visible, with the wished count.
struct FestivalWishListToolbarButton: View {
    let festival: Festival

    @Environment(FestivalItemJournalStore.self) private var journal

    var body: some View {
        let count = FestivalTracker.wishSummary(in: festival, entries: journal.entries).wished
        NavigationLink {
            FestivalWishListView(festival: festival)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: count > 0 ? "bookmark.fill" : "bookmark")
                if count > 0 {
                    Text("\(count)").font(.footnote.weight(.semibold).monospacedDigit())
                }
            }
        }
        .accessibilityLabel(count > 0 ? "My wish list, \(count) items" : "My wish list")
        .accessibilityIdentifier("parkio.festival.wishListButton")
    }
}

/// The small capsule under the festival card on the EPCOT home screen. Shown only when something is wished; the card itself is untouched.
struct FestivalWishListLink: View {
    let festival: Festival

    @Environment(FestivalItemJournalStore.self) private var journal
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var isLargeText: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        let count = FestivalTracker.wishSummary(in: festival, entries: journal.entries).wished
        if count > 0 {
            HStack {
                NavigationLink {
                    FestivalWishListView(festival: festival)
                } label: {
                    HStack(spacing: isLargeText ? AppSpacing.md : 6) {
                        Image(systemName: "bookmark.fill")
                        Text("My festival wish list (\(count))")
                            .multilineTextAlignment(.leading)
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(festival.park.accentColor)
                    .padding(.horizontal, isLargeText ? AppSpacing.lg : AppSpacing.md)
                    .padding(.vertical, isLargeText ? AppSpacing.md : 7)
                    // A capsule's round ends cut into the text once it takes two lines.
                    .background(festival.park.accentColor.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: isLargeText ? AppRadius.xl : AppRadius.full,
                                                     style: .continuous))
                    .minimumTapArea()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("parkio.festival.homeWishLink")
                Spacer(minLength: 0)
            }
        }
    }
}
