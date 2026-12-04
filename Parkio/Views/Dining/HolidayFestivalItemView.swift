// HolidayFestivalItemView.swift — one festival food or drink item: its booth,
// price and tags, and the guest's own Wished / Tasted / Favorite, rating,
// notes and photos. All of it is private and saved on the phone only
// (FestivalItemJournalStore).

import SwiftUI
import PhotosUI

struct HolidayFestivalItemView: View {
    let booth: HolidayFestivalBooth
    let item: HolidayFestivalItem
    var accent: Color = .accentColor

    @Environment(FestivalItemJournalStore.self) private var journal
    @State private var pickedPhotos: [PhotosPickerItem] = []
    @State private var photoFailed = false
    @FocusState private var notesFocused: Bool

    private var itemID: String { booth.itemID(for: item) }
    private var entry: FestivalItemJournalEntry { journal.entry(for: itemID) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                header

                // What other Parkio guests rated — shared, from the server.
                CommunityRatingSection(
                    festivalItemID: itemID, itemName: item.name, accentColor: accent,
                    prefillOverall: { journal.entry(for: itemID).rating }
                )
                .padding(.horizontal, AppSpacing.screenEdge)

                // Everything below stays on this phone.
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your private notes")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(AppColor.textPrimary)
                        Text("Wished, Tasted, Favorite, your rating, notes and photos. Only on this phone.")
                            .font(.caption)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                    .padding(.horizontal, AppSpacing.screenEdge)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)

                    stateToggles
                    ratingCard
                    notesCard
                    photosCard
                }

                Text("Your wishes, rating, notes and photos stay on this phone.")
                    .font(.caption)
                    .foregroundStyle(AppColor.textTertiary)
                    .padding(.horizontal, AppSpacing.screenEdge)
            }
            .padding(.vertical, AppSpacing.md)
            .padding(.bottom, AppSpacing.xxxl)
            // Tapping outside the notes field closes the keyboard.
            .contentShape(Rectangle())
            .onTapGesture { notesFocused = false }
        }
        .background(AppColor.background.ignoresSafeArea())
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { notesFocused = false }
                    .accessibilityIdentifier("parkio.festival.item.notesDone")
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .accessibilityIdentifier("parkio.festival.item.screen")
        .alert("That photo couldn't be saved", isPresented: $photoFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(item.name)
                .font(.title2.weight(.bold))
                .foregroundStyle(AppColor.textPrimary)

            // What is in it, right under the name; wraps fully.
            if let description = item.description, !description.isEmpty {
                Text(description)
                    .font(.body)
                    .foregroundStyle(AppColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 2) {
                if let country = booth.country {
                    Text(country)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(booth.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)
                // The booth's own location is skipped when it only repeats the country above.
                if let place = item.servedAt ?? booth.locationBelowHeadline {
                    Text(place)
                        .font(.caption)
                        .foregroundStyle(AppColor.textSecondary)
                }
                Text(booth.area)
                    .font(.caption)
                    .foregroundStyle(AppColor.textSecondary)
            }

            Text(item.price)
                .font(.title3.weight(.semibold))
                .foregroundStyle(AppColor.textPrimary)

            HStack(spacing: 6) {
                tag(item.isDrink ? "Drink" : "Food", color: .gray)
                if item.plantBased { tag("Plant-based", color: .green) }
                if item.cookieStroll {
                    tag("🍪", color: .brown).accessibilityLabel("Holiday Cookie Stroll item")
                }
                switch item.alcohol {
                case .always:   tag("21+", color: .red)
                case .optional: tag("21+ option", color: .red)
                case .none:     EmptyView()
                }
            }
        }
        .padding(.horizontal, AppSpacing.screenEdge)
        .accessibilityElement(children: .combine)
    }

    // MARK: Wished / Tasted / Favorite

    private var stateToggles: some View {
        HStack(spacing: AppSpacing.sm) {
            toggleButton("Wished", on: "bookmark.fill", off: "bookmark", isOn: entry.wished, tint: accent,
                         id: "wished") { journal.toggleWished(itemID) }
            toggleButton("Tasted", on: "checkmark.circle.fill", off: "checkmark.circle", isOn: entry.tasted,
                         tint: .green, id: "tasted") { journal.toggleTasted(itemID) }
            toggleButton("Favorite", on: "heart.fill", off: "heart", isOn: entry.favorite, tint: .pink,
                         id: "favorite") { journal.toggleFavorite(itemID) }
        }
        .padding(.horizontal, AppSpacing.screenEdge)
    }

    private func toggleButton(_ title: String, on: String, off: String, isOn: Bool, tint: Color,
                              id: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            AppHaptic.light()
        } label: {
            VStack(spacing: 4) {
                // The icon is decoration. SF Symbols such as checkmark.circle carry their
                // own spoken description ("Selected") and Selected trait, which showed
                // up under the toggle whether it was on or off.
                Image(systemName: isOn ? on : off)
                    .font(.title3)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(isOn ? .white : tint)
            .background(isOn ? tint : tint.opacity(0.12), in: RoundedRectangle(cornerRadius: AppRadius.lg))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // One element that reads "<title>, on|off" and nothing else.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "on" : "off")
        .accessibilityAddTraits([.isButton, .isToggle])
        .accessibilityIdentifier("parkio.festival.item.\(id)")
    }

    // MARK: Rating

    private var ratingCard: some View {
        card("My rating") {
            // Half stars; tapping the current value clears it. Private: it never leaves this phone.
            CommunityStarRatingInput(
                dimension: "Private",
                value: Binding(
                    get: { entry.rating },
                    set: { journal.setRating($0, for: itemID) }
                ),
                isOptional: true,
                accentColor: .yellow,
                identifierPrefix: "parkio.festival.item."
            )
            Text(entry.rating.map { "\(RatingText.stars($0)) of 5 — only you see this" } ?? "Tap a star. Only you see this.")
                .font(.caption)
                .foregroundStyle(AppColor.textSecondary)
        }
    }

    // MARK: Notes

    private var notesCard: some View {
        card("Private notes") {
            TextEditor(text: Binding(
                get: { entry.notes },
                set: { journal.setNotes($0, for: itemID) }
            ))
            .frame(minHeight: 96)
            .focused($notesFocused)
            .scrollContentBackground(.hidden)
            .padding(6)
            .background(AppColor.background, in: RoundedRectangle(cornerRadius: AppRadius.md))
            .overlay {
                RoundedRectangle(cornerRadius: AppRadius.md)
                    .strokeBorder(AppColor.textTertiary.opacity(0.35), lineWidth: 1)
            }
            .overlay(alignment: .topLeading) {
                if entry.notes.isEmpty {
                    Text("How was it? Tap to add a note.")
                        .font(.body)
                        .foregroundStyle(AppColor.textTertiary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 14)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityLabel("Private notes")
            .accessibilityIdentifier("parkio.festival.item.notes")
        }
    }

    // MARK: Photos

    private var photosCard: some View {
        card("My photos") {
            if !entry.photoFiles.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: AppSpacing.sm)], spacing: AppSpacing.sm) {
                    ForEach(entry.photoFiles, id: \.self) { file in
                        FestivalPhotoThumb(url: journal.photoURL(file)) {
                            journal.removePhoto(file, for: itemID)
                        }
                    }
                }
            }
            PhotosPicker(selection: $pickedPhotos, maxSelectionCount: 5, matching: .images) {
                Label(entry.photoFiles.isEmpty ? "Add photos" : "Add more photos", systemImage: "photo.badge.plus")
                    .font(.subheadline.weight(.semibold))
            }
            .accessibilityIdentifier("parkio.festival.item.addPhotos")
            .onChange(of: pickedPhotos) { _, picks in
                guard !picks.isEmpty else { return }
                Task {
                    var failed = false
                    for pick in picks {
                        if let data = try? await pick.loadTransferable(type: Data.self),
                           journal.addPhoto(data, for: itemID) {
                            continue
                        }
                        failed = true
                    }
                    pickedPhotos = []
                    photoFailed = failed
                }
            }
        }
    }

    // MARK: Pieces

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColor.textPrimary)
            content()
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        .padding(.horizontal, AppSpacing.screenEdge)
    }

    private func tag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.12), in: Capsule())
    }
}

/// A saved photo with a remove button.
private struct FestivalPhotoThumb: View {
    let url: URL
    let remove: () -> Void

    var body: some View {
        // A fixed-height cell with the photo laid over it, so a wide photo is
        // cropped to the cell instead of spilling past the card's edge.
        Color.gray.opacity(0.15)
            .frame(height: 96)
            .frame(maxWidth: .infinity)
            .overlay {
                if let image = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.md))
        .overlay(alignment: .topTrailing) {
            Button(role: .destructive, action: remove) {
                Image(systemName: "xmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .black.opacity(0.6))
                    .font(.title3)
                    .padding(4)
            }
            .accessibilityLabel("Remove photo")
        }
    }
}
