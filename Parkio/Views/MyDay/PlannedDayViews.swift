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

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.sm) {
                chip("Today", detail: nil, key: nil)
                ForEach(store.upcomingDays) { day in
                    chip(day.shortLabel, detail: day.park.shortName, key: day.key)
                }
                Button {
                    AppHaptic.light()
                    onAddDay()
                } label: {
                    Label("Plan a day", systemImage: "calendar.badge.plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, AppSpacing.md)
                        .frame(minHeight: 44)
                        .background(Color.accentColor.opacity(0.10), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("parkio.plan.addDay")

                ForEach(store.pastDays) { day in
                    chip(day.shortLabel, detail: "Past", key: day.key)
                        .opacity(0.65)
                }
            }
            .padding(.horizontal, AppSpacing.screenEdge)
        }
        .padding(.vertical, AppSpacing.xs)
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
            HStack(spacing: AppSpacing.xs) {
                Text(title).font(.subheadline.weight(.semibold))
                if let detail { Text(detail).font(.caption) }
            }
            .foregroundStyle(isSelected ? .white : AppColor.textPrimary)
            .padding(.horizontal, AppSpacing.md)
            .frame(minHeight: 44)
            .background(isSelected ? Color.accentColor : AppColor.card, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([title, detail].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(key.map { "parkio.plan.day.\($0)" } ?? "parkio.plan.day.today")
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

    private var isPast: Bool { day.key < MyDayStore.todayKey }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(day.longLabel)
                        .font(.headline)
                        .foregroundStyle(AppColor.textPrimary)
                        .accessibilityIdentifier("parkio.plan.title")
                    Text(day.park.displayName)
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                }
                Spacer()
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
                    Label("Add rides, food & shows", systemImage: "plus.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, AppSpacing.md)
                        .foregroundStyle(.white)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.md))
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
                .frame(width: 44, height: 44)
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
