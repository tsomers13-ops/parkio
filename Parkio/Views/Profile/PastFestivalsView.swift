// PastFestivalsView.swift — "Past festivals": the food and drinks a guest wished, tasted,
// favorited, wrote about, photographed or rated at a festival that is over. Reached from
// the Profile tab, where its row only shows when there is something in it.
//
// Tapping one opens the same item screen as during the festival, so notes, photos and the
// guest's rating can still be read, changed or removed.

import SwiftUI

struct PastFestivalsView: View {
    let ratings: PastFestivalRatingsModel

    @Environment(FestivalItemJournalStore.self) private var journal
    /// Taken when the screen appears, not live: clearing the last thing saved for an item
    /// on its own screen must not pull the row, and that screen, away.
    @State private var festivals: [PastFestivalNotes]?

    var body: some View {
        List {
            if let festivals {
                if festivals.isEmpty {
                    Section {
                        Text("Nothing saved from past festivals.")
                            .font(.subheadline)
                            .foregroundStyle(AppColor.textSecondary)
                            .accessibilityIdentifier("parkio.pastFestivals.empty")
                    }
                    .listRowBackground(AppColor.card)
                }
                ForEach(festivals) { notes in
                    Section {
                        ForEach(notes.booths) { booth in
                            ForEach(booth.items) { item in
                                NavigationLink {
                                    FestivalItemView(festival: notes.festival, booth: booth, item: item,
                                                     accent: notes.festival.park.accentColor)
                                } label: {
                                    PastFestivalItemRow(
                                        booth: booth, item: item,
                                        entry: journal.entry(for: item.id),
                                        rating: ratings.ratings[notes.festival.id]?[item.id],
                                        accent: notes.festival.park.accentColor
                                    )
                                }
                                .accessibilityIdentifier("parkio.pastFestivals.item")
                            }
                        }
                    } header: {
                        header(notes)
                    }
                    .listRowBackground(AppColor.card)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AppColor.background.ignoresSafeArea())
        .navigationTitle("Past festivals")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("parkio.pastFestivals.screen")
        .onAppear { gather() }
        .task {
            await ratings.refresh()
            gather()
        }
    }

    private func gather() {
        festivals = PastFestivalNotes.all(entries: journal.entries, ratings: ratings.ratings)
    }

    private func header(_ notes: PastFestivalNotes) -> some View {
        let festival = notes.festival
        return VStack(alignment: .leading, spacing: 2) {
            Label(festival.name, systemImage: festival.symbol)
                .font(.headline)
                .foregroundStyle(AppColor.textPrimary)
            Text("\(festival.firstDay.shortLabel) to \(festival.lastDay.shortLabel), \(String(festival.lastDay.year))")
                .font(.caption)
                .foregroundStyle(AppColor.textSecondary)
        }
        .textCase(nil)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

private struct PastFestivalItemRow: View {
    let booth: FestivalBooth
    let item: FestivalItem
    let entry: FestivalItemJournalEntry
    let rating: Double?
    let accent: Color

    private var note: String { entry.notes.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColor.textPrimary)
            Text(booth.spokenName)
                .font(.caption)
                .foregroundStyle(AppColor.textSecondary)
            if !note.isEmpty {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(2)
            }
            HStack(spacing: AppSpacing.sm) {
                if let rating {
                    HStack(spacing: 2) {
                        Text(RatingText.stars(rating))
                        Image(systemName: "star.fill").foregroundStyle(AppColor.starGold)
                    }
                }
                if entry.wished   { Image(systemName: "bookmark.fill").foregroundStyle(accent) }
                if entry.tasted   { Image(systemName: "checkmark.circle.fill").foregroundStyle(AppColor.success) }
                if entry.favorite { Image(systemName: "heart.fill").foregroundStyle(AppColor.pink) }
                if !entry.photoFiles.isEmpty {
                    HStack(spacing: 2) {
                        Image(systemName: "photo")
                        Text("\(entry.photoFiles.count)")
                    }
                    .foregroundStyle(AppColor.textSecondary)
                }
            }
            .font(.footnote)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [item.name, booth.spokenName]
        if let rating { parts.append("you rated it \(RatingText.stars(rating)) out of 5") }
        if entry.wished { parts.append("wished") }
        if entry.tasted { parts.append("tasted") }
        if entry.favorite { parts.append("favorite") }
        if !entry.photoFiles.isEmpty {
            parts.append(entry.photoFiles.count == 1 ? "1 photo" : "\(entry.photoFiles.count) photos")
        }
        if !note.isEmpty { parts.append("note: \(note)") }
        return parts.joined(separator: ", ")
    }
}
