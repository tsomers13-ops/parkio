// FestivalMapViews.swift — a festival's pins on the map and the sheet that opens
// when one is tapped.
//
//   • FestivalBoothPin — a numbered circle (the booth's number
//     on the official festival map board) or, for booths the board doesn't
//     number, a smaller quieter circle.
//   • FestivalShowPin  — a lettered rounded square (the board's show spots).
//   • FestivalPinSheet — a booth's name, location and full menu with Add to My
//     Day and the Wished / Tasted / Favorite toggles (the same private journal
//     the festival screen uses), or a show's times and status. There is no Log
//     Ride button and no wait time: these are not rides.

import SwiftUI

// MARK: - Pins

struct FestivalBoothPin: View {
    let pin: FestivalMapPin
    let action: () -> Void

    private static let red = Color(red: 0.70, green: 0.10, blue: 0.18)

    var body: some View {
        Button(action: action) {
            if let number = pin.label {
                Text(number)
                    .font(.system(size: 14, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Self.red, in: Circle())
                    .overlay { Circle().strokeBorder(.white, lineWidth: 1.5) }
                    .shadow(color: .black.opacity(0.28), radius: 2, y: 1)
            } else {
                // Not numbered on the board: smaller and quieter.
                Image(systemName: "fork.knife")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Self.red)
                    .frame(width: 20, height: 20)
                    .background(.white.opacity(0.92), in: Circle())
                    .overlay { Circle().strokeBorder(Self.red.opacity(0.7), lineWidth: 1.5) }
                    .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
            }
        }
        .buttonStyle(.plain)
        .frame(minWidth: 32, minHeight: 32)
        .contentShape(Circle())
        .accessibilityLabel(pin.label.map { "Booth \($0), \(pin.name)" } ?? pin.name)
        .accessibilityIdentifier(pin.label.map { "parkio.map.festival.booth.\($0)" } ?? "parkio.map.festival.booth.\(pin.id)")
    }
}

struct FestivalShowPin: View {
    let pin: FestivalMapPin
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(pin.label ?? "")
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Color.purple, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(.white, lineWidth: 1.5) }
                .shadow(color: .black.opacity(0.28), radius: 2, y: 1)
        }
        .buttonStyle(.plain)
        .frame(minWidth: 32, minHeight: 32)
        .contentShape(Rectangle())
        .accessibilityLabel("Show \(pin.label ?? ""), \(pin.name)")
        .accessibilityIdentifier("parkio.map.festival.show.\(pin.label ?? "")")
    }
}

// MARK: - Sheet

private struct FestivalSheetTopKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct FestivalPinSheet: View {
    let pin: FestivalMapPin
    var now: Date? = nil
    /// True while the sheet is at medium height: a downward drag from the top
    /// of the list then dismisses it. (At large height the system shrinks it.)
    var dismissesOnPullDown = false

    @Environment(\.dismiss) private var dismiss
    @State private var listIsAtTop = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                switch pin.kind {
                case .booth(let booth): FestivalBoothSheetContent(festival: pin.festival, booth: booth, now: now ?? Date())
                case .show(let spot):   FestivalShowSheetContent(festival: pin.festival, spot: spot, now: now ?? Date())
                }
            }
            .padding(.horizontal, AppSpacing.screenEdge)
            .padding(.top, AppSpacing.lg)
            .padding(.bottom, AppSpacing.xxxl)
            // Reports how far the content's top has scrolled (0 at the top).
            .background(alignment: .top) {
                GeometryReader { proxy in
                    Color.clear.preference(key: FestivalSheetTopKey.self,
                                           value: proxy.frame(in: .named("festivalSheetScroll")).minY)
                }
            }
        }
        .coordinateSpace(name: "festivalSheetScroll")
        .onPreferenceChange(FestivalSheetTopKey.self) { listIsAtTop = $0 >= -1 }
        // The sheet's own swipe-to-dismiss doesn't start from inside the list
        // (it only worked from the grabber), so a pull-down at the top of the
        // list dismisses it here.
        .simultaneousGesture(
            DragGesture(minimumDistance: 24).onEnded { value in
                let down = value.translation.height
                guard dismissesOnPullDown, listIsAtTop, down > 70, down > abs(value.translation.width) * 1.5 else { return }
                dismiss()
            }
        )
        .background(AppColor.background.ignoresSafeArea())
        .accessibilityIdentifier("parkio.map.festival.sheet")
    }
}

private struct FestivalBoothSheetContent: View {
    let festival: Festival
    let booth: FestivalBooth
    let now: Date

    @Environment(MyDayStore.self) private var myDay
    @Environment(FestivalItemJournalStore.self) private var journal

    private var accent: Color { Color(light: "#B31A2E", dark: "#F08A98") }

    var body: some View {
        header

        if let note = booth.note {
            Text(note)
                .font(.footnote)
                .foregroundStyle(AppColor.textSecondary)
        }

        addToMyDay

        VStack(alignment: .leading, spacing: 0) {
            // The same Food / Drinks / Drinks with alcohol grouping as the festival list.
            ForEach(Array(booth.itemsByType.enumerated()), id: \.element.id) { groupIndex, group in
                if groupIndex > 0 { Divider().padding(.vertical, AppSpacing.xs) }
                FestivalItemGroupHeading(type: group.type)
                    .padding(.top, AppSpacing.sm)
                ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { Divider() }
                    FestivalSheetItemRow(item: item, trail: festival.trail, entry: journal.entry(for: item.id), accent: accent,
                                         onWished: { journal.toggleWished(item.id) },
                                         onTasted: { journal.toggleTasted(item.id) },
                                         onFavorite: { journal.toggleFavorite(item.id) })
                        .padding(.vertical, AppSpacing.sm)
                }
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
    }

    private var header: some View {
        HStack(alignment: .top, spacing: AppSpacing.md) {
            if let number = booth.mapNumber {
                Text("\(number)")
                    .font(.system(size: 20, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color(hex: "#B31A2E"), in: Circle())
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                if let country = booth.country {
                    // Country first; the booth name sits under it, smaller.
                    Text(country)
                        .font(.title2.bold())
                        .foregroundStyle(AppColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(booth.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(booth.name)
                        .font(.title3.bold())
                        .foregroundStyle(AppColor.textPrimary)
                }
                Text([booth.locationBelowHeadline, booth.area].compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(booth.spokenName), \([booth.locationBelowHeadline, booth.area].compactMap { $0 }.joined(separator: ", "))")
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var addToMyDay: some View {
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
                Label(added ? "On My Day" : "Add to My Day", systemImage: added ? "checkmark" : "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(added ? AppColor.skeleton : AppColor.textPrimary,
                                in: RoundedRectangle(cornerRadius: AppRadius.md))
                    .foregroundStyle(added ? AppColor.textSecondary : Color(.systemBackground))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("parkio.map.festival.addToMyDay")
        }
    }
}

/// One menu item with its price, tags and the three tracker toggles.
private struct FestivalSheetItemRow: View {
    let item: FestivalItem
    let trail: FestivalTrail?
    let entry: FestivalItemJournalEntry
    let accent: Color
    let onWished: () -> Void
    let onTasted: () -> Void
    let onFavorite: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The toggle buttons grow with the text so the larger icons never overlap.
    @ScaledMetric(relativeTo: .body) private var toggleSize: CGFloat = 34

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                Text(item.name)
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if item.price.count <= 14 && !dynamicTypeSize.isAccessibilitySize {
                    Text(item.price)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AppColor.textPrimary)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            // What is in it; two lines at most here (the sheet is short).
            if let description = item.description, !description.isEmpty {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            // A long price, or any price at accessibility text sizes, gets its own line so the
            // name keeps the full width and never breaks mid-word.
            if item.price.count > 14 || dynamicTypeSize.isAccessibilitySize {
                Text(item.price)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppColor.textPrimary)
            }

            HStack(spacing: 6) {
                FlowRow(spacing: 6) {
                    if let servedAt = item.servedAt {
                        Text(servedAt).font(.caption2).foregroundStyle(AppColor.textTertiary)
                    }
                    if item.plantBased { tag("Plant-based", AppColor.success) }
                    if item.onTrail, let trail { tag(trail.mark, AppColor.brown) }
                    switch item.alcohol {
                    case .always:   tag("21+", AppColor.error)
                    case .optional: tag("21+ option", AppColor.error)
                    case .none:     EmptyView()
                    }
                }
                Spacer(minLength: 0)
                // At accessibility text sizes the three buttons take their own line.
                if !dynamicTypeSize.isAccessibilitySize { toggles }
            }
            if dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: AppSpacing.md) {
                    toggles
                    Spacer(minLength: 0)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var toggles: some View {
        toggle("bookmark", "bookmark.fill", "Wished", entry.wished, accent, onWished)
        toggle("checkmark.circle", "checkmark.circle.fill", "Tasted", entry.tasted, AppColor.success, onTasted)
        toggle("heart", "heart.fill", "Favorite", entry.favorite, AppColor.pink, onFavorite)
    }

    private func toggle(_ off: String, _ on: String, _ label: String, _ isOn: Bool, _ tint: Color,
                        _ action: @escaping () -> Void) -> some View {
        Button {
            action()
            AppHaptic.light()
        } label: {
            Image(systemName: isOn ? on : off)
                .font(.body)
                .foregroundStyle(isOn ? tint : AppColor.textTertiary)
                .accessibilityHidden(true)   // symbols such as checkmark.circle speak "Selected" on their own
                .frame(width: toggleSize, height: toggleSize)
                .minimumTapArea()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(item.name)")
        .accessibilityValue(isOn ? "on" : "off")
        .accessibilityAddTraits([.isButton, .isToggle])
        .accessibilityIdentifier("parkio.map.festival.\(label.lowercased())")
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

private struct FestivalShowSheetContent: View {
    let festival: Festival
    let spot: FestivalShowSpot
    let now: Date

    private var entry: FestivalShowEntry? { festival.showEntry(for: spot) }
    private var status: FestivalShowStatus { entry?.row?.status(on: now) ?? .upcoming }

    /// Who is on tonight, when the spot is a section with a lineup by date.
    private var tonight: FestivalShowRow? {
        entry?.section.flatMap { festival.tonight(in: $0, on: now) }
    }

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.md) {
            Text(spot.letter)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color.purple, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(spot.name)
                    .font(.title3.bold())
                    .foregroundStyle(AppColor.textPrimary)
                Text(spot.location)
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
            }
            Spacer(minLength: 0)
            if status == .ended {
                Text("Ended")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColor.textTertiary)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(AppColor.textTertiary.opacity(0.14), in: Capsule())
            }
        }

        if let entry {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                if let lineup = entry.section?.lineup, let tonight {
                    Label("\(lineup.tonightLabel): \(tonight.text)", systemImage: "moon.stars.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                }
                Text(entry.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(status == .ended ? AppColor.textTertiary : AppColor.textPrimary)
                Text(entry.text)
                    .font(.subheadline)
                    .foregroundStyle(status == .ended ? AppColor.textTertiary : AppColor.textSecondary)
                if let queue = entry.section?.queueNote {
                    Text(queue).font(.caption).foregroundStyle(AppColor.textSecondary)
                }
                FestivalAddShowMenu(
                    festival: festival,
                    title: entry.title,
                    times: entry.row.map(FestivalShowtimes.showtimes(for:))
                        ?? entry.section.map(FestivalShowtimes.showtimes(for:)) ?? [],
                    location: entry.row?.location ?? entry.section?.location,
                    detail: entry.section?.detail(performer: tonight),
                    now: now
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(AppSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
        }
    }
}
