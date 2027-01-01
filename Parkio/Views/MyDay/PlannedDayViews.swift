// PlannedDayViews.swift — the day strip at the top of My Day and the card above a planned day.
//
// A planned day only shows what is known for that date: the park's published hours. Wait
// times and showtimes exist for today alone, and the card says so.

import SwiftUI

// MARK: - Day strip

struct PlanDayStrip: View {
    /// nil → Today.
    @Binding var selection: String?
    let onAddDay: () -> Void

    @Environment(MyDayStore.self) private var store
    @Environment(\.accentFill) private var accentFill

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // A chip per day filled more than a screen here once a few days were planned, so
            // the days are one button with a menu and the height stays the same.
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                if store.upcomingDays.isEmpty && store.pastDays.isEmpty {
                    chip("Today", detail: nil, key: nil)
                } else {
                    dayMenu
                }
                addDayButton
            }
            .padding(.horizontal, AppSpacing.screenEdge)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, AppSpacing.xs)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppSpacing.sm) {
                        comingDays
                        addDayButton
                        pastDays
                    }
                    .padding(.horizontal, AppSpacing.screenEdge)
                }
                // A day that was just planned can be past the edge: bring its chip in.
                .onAppear { proxy.scrollTo(chipID(shownKey), anchor: .center) }
                .onChange(of: shownKey) { _, key in
                    withAnimation(AppMotion.standard) { proxy.scrollTo(chipID(key), anchor: .center) }
                }
            }
            .padding(.vertical, AppSpacing.xs)
        }
    }

    private func chipID(_ key: String?) -> String { "parkio.plan.day.\(key ?? "today")" }

    /// Every day in one button, for the accessibility text sizes. It shows the chosen day.
    private var dayMenu: some View {
        let shown = store.day(shownKey)
        let title = shown?.shortLabel ?? "Today"
        let detail = shown.map { $0.key < MyDayStore.todayKey ? "Past" : $0.park.shortName }
        return Menu {
            menuItem("Today", key: nil)
            ForEach(store.upcomingDays) { day in
                menuItem("\(day.shortLabel), \(day.park.shortName)", key: day.key)
            }
            if !store.pastDays.isEmpty {
                Section("Past") {
                    ForEach(store.pastDays) { day in
                        menuItem("\(day.shortLabel), \(day.park.shortName)", key: day.key)
                    }
                }
            }
        } label: {
            HStack(spacing: AppSpacing.sm) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.subheadline.weight(.semibold))
                    if let detail { Text(detail).font(.caption) }
                }
                Image(systemName: "chevron.down").font(.caption.weight(.bold))
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(.white)
            .padding(.vertical, AppSpacing.xs)
            .padding(.horizontal, AppSpacing.md)
            .frame(minHeight: 44)
            .background(accentFill, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .accessibilityLabel([title, detail].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint("Choose a day")
        .accessibilityIdentifier("parkio.plan.dayMenu")
    }

    private func menuItem(_ title: String, key: String?) -> some View {
        Button {
            withAnimation(AppMotion.standard) { selection = key }
            AppHaptic.selection()
        } label: {
            if shownKey == key { Label(title, systemImage: "checkmark") } else { Text(title) }
        }
        .accessibilityIdentifier(chipID(key))
    }

    @ViewBuilder
    private var comingDays: some View {
        chip("Today", detail: nil, key: nil)
        ForEach(store.upcomingDays) { day in
            chip(day.shortLabel, detail: day.park.shortName, key: day.key)
        }
    }

    private var pastDays: some View {
        ForEach(store.pastDays) { day in
            chip(day.shortLabel, detail: "Past", key: day.key)
                .opacity(0.8)
        }
    }

    private var addDayButton: some View {
        Button {
            AppHaptic.light()
            onAddDay()
        } label: {
            // Not a Label: at the accessibility sizes this sits in a List, where a Label
            // lost its words.
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.plus").accessibilityHidden(true)
                Text("Plan a day")
            }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, AppSpacing.md)
                .frame(minHeight: 44)
                .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("parkio.plan.addDay")
    }

    /// A selected day that has arrived or was deleted reads as Today, as My Day does.
    private var shownKey: String? {
        store.day(selection).flatMap { $0.key == MyDayStore.todayKey ? nil : $0.key }
    }

    private func chip(_ title: String, detail: String?, key: String?) -> some View {
        let isSelected = shownKey == key
        return Button {
            withAnimation(AppMotion.standard) { selection = key }
            AppHaptic.selection()
        } label: {
            AdaptiveStack(spacing: AppSpacing.xs, stackedSpacing: 0) {
                Text(title).font(.subheadline.weight(.semibold))
                if let detail { Text(detail).font(.caption) }
            }
            .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? AppSpacing.xs : 0)
            .foregroundStyle(isSelected ? .white : AppColor.textPrimary)
            .padding(.horizontal, AppSpacing.md)
            .frame(minHeight: 44)
            .background(isSelected ? accentFill : AppColor.card,
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel([title, detail].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(chipID(key))
        .id(chipID(key))
    }
}

// MARK: - Planned day card

struct PlannedDayCard: View {
    let day: PlanDay
    let onBrowse: () -> Void
    let onChangeDate: () -> Void
    let onDelete: () -> Void

    private enum Hours: Equatable {
        case loading, notOut, unavailable
        case open(ParkHours)
    }

    @State private var hours: Hours = .loading
    @Environment(MyDayStore.self) private var store
    @Environment(\.accentFill) private var accentFill

    private var isPast: Bool { day.key < MyDayStore.todayKey }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            // The options go under the date at the accessibility text sizes: beside them,
            // "Wednesday" broke in two.
            AdaptiveStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(day.longLabel)
                        .font(.headline)
                        .foregroundStyle(AppColor.textPrimary)
                        .accessibilityIdentifier("parkio.plan.title")
                    Text(day.park.displayName)
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                }
                // Inside the list the date stayed on one line and ended in "…".
                .fixedSize(horizontal: false, vertical: true)
                AdaptiveSpacer()
                options
            }

            if !isPast {
                if let line = hoursLine {
                    Text(line)
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textPrimary)
                        .accessibilityIdentifier("parkio.plan.hours")
                }
                Text("Wait times and showtimes are only out on the day itself. They'll show here then, and you can log rides and check things off.")
                    .font(.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if case .open = hours { ThemeParksAttribution() }

                Button {
                    AppHaptic.light()
                    onBrowse()
                } label: {
                    Label("Add rides, food, shows & shops", systemImage: "plus.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, AppSpacing.md)
                        .foregroundStyle(.white)
                        .background(accentFill, in: RoundedRectangle(cornerRadius: AppRadius.md))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("parkio.plan.browse")
            }
        }
        .padding(AppSpacing.md)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: AppRadius.lg))
        .task(id: day) { await loadHours() }
    }

    private var options: some View {
        Menu {
            if !isPast {
                Button(action: onChangeDate) { Label("Change date", systemImage: "calendar") }
                Menu {
                    ForEach(Park.allCases) { park in
                        Button {
                            store.setPark(park, on: day.key)
                        } label: {
                            if park == day.park {
                                Label(park.displayName, systemImage: "checkmark")
                            } else {
                                Text(park.displayName)
                            }
                        }
                    }
                } label: {
                    Label("Change park", systemImage: "building.columns")
                }
            }
            Button(role: .destructive, action: onDelete) { Label("Delete this day", systemImage: "trash") }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Day options")
        .accessibilityIdentifier("parkio.plan.options")
    }

    private var hoursLine: String? {
        switch hours {
        case .loading:     return nil
        case .notOut:      return "Park hours for this day aren't out yet."
        case .unavailable: return "Couldn't load park hours right now."
        case .open(let hours):
            let zone = day.park.timeZone
            return "Open \(LiveShowtimes.label(hours.openTime, in: zone)) to \(LiveShowtimes.label(hours.closeTime, in: zone)). Hours can still change."
        }
    }

    private func loadHours() async {
        hours = .loading
        guard !isPast else { return }
        let result: Hours
        do {
            result = .open(try await ParkHoursAPIService.shared.fetchHours(for: day.park, on: day.key))
        } catch ParkHoursAPIError.noScheduleEntry {
            result = .notOut
        } catch {
            result = .unavailable
        }
        // Switching days quickly cancels this one; its answer is not for the new day.
        guard !Task.isCancelled else { return }
        hours = result
    }
}
