// ShowtimesTodayViews.swift — "Showtimes today" on the home screen, the full list
// it links to, and the ThemeParks.wiki attribution that goes under every live list.

import SwiftUI

// MARK: - Attribution

/// "Powered by ThemeParks.wiki", the same link the About screen has.
struct ThemeParksAttribution: View {
    var body: some View {
        if let url = URL(string: "https://www.themeparks.wiki") {
            Link(destination: url) {
                Label("Powered by ThemeParks.wiki", systemImage: "link")
                    .font(.caption2)
                    .foregroundStyle(AppColor.textTertiary)
            }
            // Inside a List row a link without a style of its own takes every tap on the row.
            .buttonStyle(.borderless)
            .accessibilityIdentifier("parkio.showtimes.attribution")
        }
    }
}

// MARK: - Time capsules

private struct ShowTimeCapsules: View {
    let labels: [String]
    let accent: Color
    /// How many times to draw at the accessibility text sizes. nil → all.
    var largeTextLimit: Int? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // One time and a half fit in a row: wrap instead of cutting the second one.
            let shown = Array(labels.prefix(largeTextLimit ?? labels.count))
            FlowRow(spacing: 6, lineSpacing: 6) {
                capsules(shown)
                if shown.count < labels.count {
                    Text("+\(labels.count - shown.count) more")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColor.textSecondary)
                        .padding(.vertical, 3)
                }
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) { capsules(labels) }
            }
        }
    }

    private func capsules(_ labels: [String]) -> some View {
        ForEach(Array(labels.enumerated()), id: \.offset) { _, label in
            Text(label)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(accent.opacity(0.12), in: Capsule())
        }
    }
}

/// Calendar button that puts one of the show's remaining times today on My Day.
/// Same pattern as FestivalAddShowMenu: a time already on My Day shows a check mark and
/// taps off again; the icon is a checkmark badge when any time is on the list.
private struct ShowAddToMyDayMenu: View {
    let entry: LiveShowEntry
    let park: Park

    @Environment(MyDayStore.self) private var myDay

    var body: some View {
        let candidates = zip(entry.times, entry.labels).map { time, label in
            (label: label, item: ShowtimeMyDay.item(for: entry, at: time, park: park))
        }
        Menu {
            ForEach(Array(candidates.enumerated()), id: \.offset) { _, candidate in
                if myDay.containsShowtime(candidate.item) {
                    Button {
                        myDay.removeShowtime(candidate.item)
                        AppHaptic.light()
                    } label: {
                        Label("\(candidate.label) · on My Day", systemImage: "checkmark")
                    }
                } else {
                    Button(candidate.label) {
                        myDay.addShowtime(candidate.item)
                        AppHaptic.light()
                    }
                }
            }
        } label: {
            let added = candidates.contains { myDay.containsShowtime($0.item) }
            Image(systemName: added ? "calendar.badge.checkmark" : "calendar.badge.plus")
                .font(.body.weight(.semibold))
                .frame(minWidth: 32, minHeight: 32)
                .minimumTapArea()
        }
        .accessibilityLabel("Add \(entry.name) to My Day")
        .accessibilityHint("Choose a showtime")
        .accessibilityIdentifier("parkio.showtimes.addToMyDay")
    }
}

struct ShowEntryRow: View {
    let entry: LiveShowEntry
    let park: Park
    /// On Home: at the accessibility text sizes only the next times are drawn, and the
    /// full list has them all.
    var isPreview = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var accent: Color { park.accentColor }

    var body: some View {
        // At the accessibility text sizes the add button goes under the times, so the name
        // gets the whole width and doesn't break inside a word.
        AdaptiveStack(alignment: .top, spacing: AppSpacing.sm) {
            // The name and times read as one element; the add button is its own.
            VStack(alignment: .leading, spacing: 6) {
                AdaptiveStack(spacing: 6, stackedSpacing: 0) {
                    Text(entry.mark)
                    Text(entry.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                }
                ShowTimeCapsules(labels: entry.labels, accent: accent, largeTextLimit: isPreview ? 2 : nil)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(entry.name), \(entry.labels.joined(separator: ", "))")

            ShowAddToMyDayMenu(entry: entry, park: park)
        }
    }
}

// MARK: - Home section

/// The next four shows (two at the accessibility text sizes) at the selected park, with the times still to come today.
/// Renders nothing when there is nothing left today or the request failed.
struct ShowtimesTodaySection: View {
    let park: Park
    var now: Date? = nil

    @Environment(LiveShowtimesModel.self) private var live: LiveShowtimesModel?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Four shows fill several screens at the accessibility text sizes.
    private var shownCount: Int { dynamicTypeSize.isAccessibilitySize ? 2 : 4 }

    var body: some View {
        if let live {
            // Re-evaluated every minute so a time disappears once it has passed.
            TimelineView(.everyMinute) { context in
                let entries = LiveShowtimes.entries(from: live.events(for: park), park: park, now: now ?? context.date)
                if !entries.isEmpty {
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        AdaptiveStack(stackedSpacing: AppSpacing.xs) {
                            Text("Showtimes today")
                                .font(.headline)
                                .foregroundStyle(AppColor.textPrimary)
                            AdaptiveSpacer()
                            NavigationLink {
                                ShowtimesTodayListView(park: park)
                            } label: {
                                Text("See all")
                                    .font(.subheadline.weight(.semibold))
                                    .minimumTapArea()
                            }
                            .accessibilityIdentifier("parkio.showtimes.seeAll")
                        }
                        ForEach(entries.prefix(shownCount)) { entry in
                            ShowEntryRow(entry: entry, park: park, isPreview: true)
                            if entry.id != entries.prefix(shownCount).last?.id { Divider() }
                        }
                        ThemeParksAttribution()
                    }
                    .padding(AppSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
                    .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("parkio.showtimes.today")
                }
            }
        }
    }
}

// MARK: - Full list

struct ShowtimesTodayListView: View {
    let park: Park
    var now: Date? = nil

    @Environment(LiveShowtimesModel.self) private var live: LiveShowtimesModel?

    var body: some View {
        TimelineView(.everyMinute) { context in
            let entries = LiveShowtimes.entries(from: live?.events(for: park) ?? [], park: park, now: now ?? context.date)
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    if entries.isEmpty {
                        Text("No more showtimes today.")
                            .font(.subheadline)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                    ForEach(entries) { entry in
                        ShowEntryRow(entry: entry, park: park)
                            .padding(AppSpacing.md)
                            .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
                    }
                    ThemeParksAttribution()
                }
                .padding(AppSpacing.screenEdge)
            }
        }
        .background(AppColor.background.ignoresSafeArea())
        .navigationTitle("Showtimes today")
        .navigationBarTitleDisplayMode(.inline)
        .task { await live?.refresh(park) }
        .accessibilityIdentifier("parkio.showtimes.list")
    }
}
