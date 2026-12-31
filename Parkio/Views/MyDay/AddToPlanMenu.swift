// AddToPlanMenu.swift — "Add to My Day" from anywhere in the app: today, a day already
// being planned, or a new date. The same entries sit in the attraction list, the detail
// sheet, Home and the map, so adding works the same way everywhere.

import SwiftUI

/// The menu entries. A day that already has the item shows a check mark and takes it off
/// again. The host presents `PlanDayPickerSheet` when `onPickDate` fires, because a sheet
/// can't be presented from inside a menu.
struct PlanDayMenuItems: View {
    let target: PlanTarget
    let store: MyDayStore
    var onChange: (String) -> Void = { _ in }
    let onPickDate: () -> Void

    var body: some View {
        entry("Today", day: nil)
        ForEach(store.upcomingDays) { day in
            entry(day.shortLabel, day: day.key)
        }
        Button(action: onPickDate) {
            Label("Add to another day…", systemImage: "calendar")
        }
    }

    @ViewBuilder
    private func entry(_ label: String, day: String?) -> some View {
        if store.contains(target, on: day) {
            Button {
                store.remove(target, on: day)
                AppHaptic.light()
                onChange(day == nil ? "Removed from My Day" : "Removed from \(label)")
            } label: {
                Label("On \(label)", systemImage: "checkmark")
            }
        } else {
            Button {
                store.add(target, on: day)
                AppHaptic.success()
                onChange(day == nil ? "Added to My Day" : "Added to \(label)")
            } label: {
                Label("Add to \(label)", systemImage: "plus.circle")
            }
        }
    }
}

/// A control that opens those entries. `label` is told whether the item is already planned,
/// today or on a day to come.
struct AddToPlanMenu<ControlLabel: View>: View {
    let target: PlanTarget
    var onChange: (String) -> Void = { _ in }
    @ViewBuilder let label: (Bool) -> ControlLabel

    @Environment(MyDayStore.self) private var store
    @State private var picksDate = false

    var body: some View {
        Menu {
            PlanDayMenuItems(target: target, store: store, onChange: onChange) { picksDate = true }
        } label: {
            label(store.isPlanned(target))
        }
        .planDayPicker(for: target, isPresented: $picksDate, store: store, onChange: onChange)
        .accessibilityLabel(store.isPlanned(target) ? "\(target.name), on My Day" : "Add \(target.name) to My Day")
        .accessibilityHint("Choose a day")
    }
}

extension View {
    /// The date sheet behind "Add to another day…".
    func planDayPicker(
        for target: PlanTarget,
        isPresented: Binding<Bool>,
        store: MyDayStore,
        onChange: @escaping (String) -> Void = { _ in }
    ) -> some View {
        sheet(isPresented: isPresented) {
            PlanDayPickerSheet(title: "Add to a day", confirm: "Add", park: target.park) { day in
                store.addDay(day)
                store.add(target, on: day.key)
                AppHaptic.success()
                onChange(day.key == MyDayStore.todayKey ? "Added to My Day" : "Added to \(day.shortLabel)")
            }
        }
    }
}

/// The calendar icon the show and festival rows already use.
struct AddToPlanIcon: View {
    let isPlanned: Bool
    let color: Color

    var body: some View {
        Image(systemName: isPlanned ? "calendar.badge.checkmark" : "calendar.badge.plus")
            .font(.body.weight(.semibold))
            .foregroundStyle(isPlanned ? AppColor.success : color)
            .frame(minWidth: 40, minHeight: 44)
            .contentShape(Rectangle())
    }
}

// MARK: - PlanDayPickerSheet

/// Pick a date from today on, and the park when it isn't settled by what is being added.
struct PlanDayPickerSheet: View {
    let title: String
    let confirm: String
    /// Non-nil → the park is known and the park row is hidden.
    let fixedPark: Park?
    let onSave: (PlanDay) -> Void

    @State private var date: Date
    @State private var park: Park
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendarTint) private var calendarTint
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(title: String, confirm: String, park fixedPark: Park? = nil, suggestedPark: Park = .magicKingdom,
         initialKey: String? = nil, onSave: @escaping (PlanDay) -> Void) {
        self.title = title
        self.confirm = confirm
        self.fixedPark = fixedPark
        self.onSave = onSave
        let start = initialKey.flatMap { PlanDates.date($0, hour: 12) }
            ?? Calendar.current.date(byAdding: .day, value: 1, to: MyDayClock.now)
            ?? MyDayClock.now
        _date = State(initialValue: max(start, MyDayClock.now))
        _park = State(initialValue: fixedPark ?? suggestedPark)
    }

    private var parkPicker: some View {
        Picker("Park", selection: $park) {
            ForEach(Park.allCases) { Text($0.displayName).tag($0) }
        }
        .accessibilityIdentifier("parkio.plan.parkPicker")
    }

    /// The same menu with the park's name on as many lines as it needs. The system's own
    /// label stays on one and read "Magi…gdom". The menu's label is the whole row, margins
    /// included, so a tap anywhere on it opens the menu.
    private var largeTextParkPicker: some View {
        Menu {
            Picker("Park", selection: $park) {
                ForEach(Park.allCases) { Text($0.displayName).tag($0) }
            }
        } label: {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text("Park").foregroundStyle(AppColor.textPrimary)
                HStack {
                    Text(park.displayName).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppSpacing.lg)
            .padding(.vertical, AppSpacing.md)
            .contentShape(Rectangle())
        }
        .listRowInsets(EdgeInsets())
        .accessibilityLabel("Park, \(park.displayName)")
        .accessibilityIdentifier("parkio.plan.parkPicker")
    }

    var body: some View {
        NavigationStack {
            Form {
                if fixedPark == nil {
                    if dynamicTypeSize.isAccessibilitySize { largeTextParkPicker } else { parkPicker }
                }
                DatePicker("Date", selection: $date,
                           in: Calendar.current.startOfDay(for: MyDayClock.now)...,
                           displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .tint(calendarTint)
                    .accessibilityIdentifier("parkio.plan.datePicker")
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirm) {
                        onSave(PlanDay(key: PlanDates.key(for: date), parkId: park.backendId))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("parkio.plan.saveDate")
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}
