// MyDayView.swift — Flexible park-day planning checklist with time-grouped sections.
//
// Feature overview:
//   • Four collapsible sections: Morning / Afternoon / Evening / Anytime
//   • Optional time slots per item — displayed as "9:30 AM" in rows
//   • Swipe-to-delete on any row
//   • Toggle checked / unchecked with checkmark animation
//   • Toolbar: Filter menu (funnel icon)  +  Sort menu (↑↓ icon)  +  Add (+)
//   • Contextual filter-empty state when a filter hides all items (separate from true-empty)
//   • Stats row: x remaining, y done
//   • "Show on Map" action for ride/show/character items with a map pin — switches to Map
//   • Long-press row to set / change / remove the scheduled time
//   • Alarm per timed item, from the time sheet, Add Item or the row (MyDayAlarms.swift)
//   • Day strip: Today, or a day planned ahead (PlanDay.swift, PlannedDayViews.swift).
//     A planned day has no live waits, Smart sort or check-off until the day comes;
//     then its items are simply part of Today.
//
// Sort modes (Anytime section only):
//   Smart — rides first, open before closed/down, shorter waits before longer.
//   Wait  — rides sorted by live wait time ascending (nil data → end); non-rides after.
//   A–Z   — all items sorted alphabetically by title.
//   Timed sections are unaffected — their time-based order is the user's explicit intent.
//
// Smart mode education layer:
//   • First-time inline explanation card (SmartExplanationCard) — shown once,
//     dismissed permanently via @AppStorage("hasSeenSmartExplanation").
//   • Subtle reinforcement line — "Optimized for your next ride" — visible whenever
//     Smart sort is active. Fades in/out with .transition(.opacity).
//   • Empty state updated to surface Smart mode as a value prop.
//
// Add Item sheet pickers:
//   • Ride / Show / Character — PlanChoicePicker, one kind each (PlanCatalog)
//   • Food — a restaurant from PlanChoicePicker, a food or drink, or both
//   • All other types (Shopping, Note, Custom) — free-form text fields
//
// Data: @Environment(MyDayStore.self) — injected once at app root.
// Navigation: @Environment(AppNavigationCoordinator.self) — for map handoff.

import SwiftUI
import SwiftData
import CoreLocation

// MARK: - Filter

private enum MyDayFilter: String, CaseIterable {
    case all       = "All"
    case remaining = "Remaining"
    case completed = "Completed"

    /// Per-item icon shown in the filter menu (replaced by "checkmark" when selected).
    var systemImage: String {
        switch self {
        case .all:       return "list.bullet"
        case .remaining: return "circle"
        case .completed: return "checkmark.circle.fill"
        }
    }
}

// MARK: - SortMode

private enum SortMode: String, CaseIterable, Identifiable {
    case smart = "Smart"
    case wait  = "Wait Time"
    case az    = "A–Z"

    var id: String { rawValue }

    /// Per-item icon shown in the sort menu (replaced by "checkmark" when selected).
    var systemImage: String {
        switch self {
        case .smart: return "sparkles"
        case .wait:  return "clock"
        case .az:    return "textformat.abc"
        }
    }
}

// MARK: - MyDayView

struct MyDayView: View {

    @Binding var selectedPark: Park

    @Environment(MyDayStore.self)                private var store
    @Environment(WaitTimeViewModel.self)         private var waitTimeVM
    @Environment(AppNavigationCoordinator.self)  private var coordinator
    @Environment(\.modelContext)                 private var modelContext

    @State private var filter:            MyDayFilter    = .all
    @State private var sortMode:          SortMode       = .smart
    @State private var isAddingItem:      Bool           = false
    /// The planned day on screen; nil → Today.
    @State private var selectedDay:       String?        = nil
    @State private var isBrowsing:        Bool           = false
    @State private var isAddingDay:       Bool           = false
    @State private var dayToMove:         PlanDay?       = nil
    @State private var dayToDelete:       PlanDay?       = nil
    @State private var editingTimeItem:   MyDayItem?     = nil
    @State private var collapsedSections: Set<MyDaySection> = []
    /// Re-read every minute so a show that has gone past turns "Missed" without a relaunch.
    @State private var clock: Date = MyDayClock.now

    /// Persisted flag: user has read and dismissed the Smart explanation card.
    /// Stored in UserDefaults so it survives app restarts.
    @AppStorage("hasSeenSmartExplanation") private var hasSeenSmartExplanation: Bool = false

    /// All rides in the SwiftData store — used to resolve MyDayItem.rideId → Ride
    /// so that liveState(matching: Ride) can be used instead of liveState(for: String).
    @Query private var allRides: [Ride]

    @Environment(\.accentFill) private var accentFill
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var isLargeText: Bool { dynamicTypeSize.isAccessibilitySize }

    // MARK: - Planned day

    /// The planned day on screen, or nil for Today. A day that has arrived (or was
    /// deleted) falls back to Today, where its items now are.
    private var plannedDay: PlanDay? {
        guard let day = store.day(selectedDay), day.key != MyDayStore.todayKey else { return nil }
        return day
    }

    /// Nothing can be checked off before the day comes.
    private var allowsCheckOff: Bool {
        guard let plannedDay else { return true }
        return plannedDay.key < MyDayStore.todayKey
    }

    private var dayItems: [MyDayItem] { store.items(on: plannedDay?.key) }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            screen
                .sheet(isPresented: $isAddingItem) {
                    AddMyDayItemSheet(park: plannedDay?.park ?? selectedPark, day: plannedDay?.key) { item, day in
                        withAnimation(AppMotion.standard) { store.add(item, on: day) }
                        AppHaptic.light()
                    }
                }
                .sheet(isPresented: $isBrowsing) {
                    PlanBrowseView(day: plannedDay?.key, park: plannedDay?.park ?? selectedPark)
                }
                // Long-press time picker sheet.
                .sheet(item: $editingTimeItem) { item in
                    TimePickerSheet(item: item) { newTime, alarm in
                        store.setScheduledTime(newTime, alarmMinutesBefore: alarm, for: item)
                    }
                }
        }
        .sheet(isPresented: $isAddingDay) {
            PlanDayPickerSheet(title: "Plan a day", confirm: "Plan", suggestedPark: selectedPark) { day in
                store.addDay(day)
                withAnimation(AppMotion.standard) { selectedDay = day.key }
            }
        }
        .sheet(item: $dayToMove) { day in
            PlanDayPickerSheet(title: "Change date", confirm: "Move", park: day.park, initialKey: day.key) { new in
                store.moveDay(day.key, to: new.key)
                withAnimation(AppMotion.standard) { selectedDay = new.key }
            }
        }
        .confirmationDialog("Delete this day?", isPresented: isConfirmingDelete,
                            titleVisibility: .visible, presenting: dayToDelete) { day in
            Button("Delete \(day.shortLabel)", role: .destructive) { delete(day) }
        } message: { day in
            Text("Everything planned for \(day.longLabel) goes with it.")
        }
    }

    private var screen: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // At the accessibility text sizes the days wrap over several lines, so they
                // scroll with the page instead of holding half of it.
                if !isLargeText { dayStrip }

                if let plannedDay {
                    plannedDayContent(plannedDay)
                } else if store.items.isEmpty {
                    emptyState
                } else {
                    listContent
                }
            }
        }
        .navigationTitle("My Day")
        .navigationBarTitleDisplayMode(.large)
        .toolbar { toolbarContent }
        // A festival's shows and booths leave Today once it is over.
        .onAppear { store.pruneFestivalItems(); clock = MyDayClock.now }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                clock = MyDayClock.now
            }
        }
    }

    private var dayStrip: some View {
        PlanDayStrip(selection: $selectedDay) { isAddingDay = true }
    }

    /// What scrolls above the first row at the accessibility text sizes.
    private func largeTextHeader<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            dayStrip
            content()
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var isConfirmingDelete: Binding<Bool> {
        Binding(get: { dayToDelete != nil }, set: { if !$0 { dayToDelete = nil } })
    }

    private func delete(_ day: PlanDay) {
        withAnimation(AppMotion.standard) {
            // Through handleDelete, so a past day's ride logs go with their items.
            for item in store.items(on: day.key) { handleDelete(item: item) }
            store.removeDay(day.key)
            selectedDay = nil
        }
    }

    // MARK: - Planned day content

    private func plannedDayContent(_ day: PlanDay) -> some View {
        List {
            if isLargeText { largeTextHeader { EmptyView() } }
            PlannedDayCard(
                day: day,
                onBrowse: { isBrowsing = true },
                onChangeDate: { dayToMove = day },
                onDelete: { dayToDelete = day }
            )
            .listRowInsets(EdgeInsets(top: 4, leading: AppSpacing.screenEdge,
                                      bottom: AppSpacing.sm, trailing: AppSpacing.screenEdge))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            if dayItems.isEmpty {
                Text("Nothing planned yet.")
                    .font(.subheadline)
                    .foregroundStyle(AppColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppSpacing.xl)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            ForEach(MyDaySection.allCases, id: \.self) { section in
                sectionContent(for: section)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    // MARK: - List content

    /// True when the current filter hides every item even though the store is non-empty.
    /// Drives the filter-empty state — distinct from the true-empty state shown when
    /// store.items is itself empty.
    private var isFilterEmpty: Bool {
        guard !store.items.isEmpty else { return false }
        return store.items.allSatisfy { !filterMatches($0) }
    }

    @ViewBuilder
    private var listHeader: some View {
        // ── Stats + clear row ──────────────────────────────────────────────
        statsRow
            .padding(.horizontal, AppSpacing.screenEdge)
            .padding(.top, AppSpacing.sm)
            .padding(.bottom, AppSpacing.xs)

        // ── Smart reinforcement text ───────────────────────────────────────
        // Visible whenever Smart sort is active. Fades in/out as the user
        // switches sort modes. No background — intentionally minimal.
        if sortMode == .smart {
            Text("Optimized for your next ride")
                .font(.footnote.weight(.medium))
                .foregroundStyle(AppColor.textSecondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.top, 2)
                .padding(.bottom, AppSpacing.sm)
                .transition(.opacity)
        }

        // ── First-time Smart explanation card ──────────────────────────────
        // Shown once when Smart sort is active and the user has not yet
        // acknowledged it. Animated in from the top; dismissed permanently.
        if sortMode == .smart && !hasSeenSmartExplanation {
            SmartExplanationCard {
                withAnimation(AppMotion.standard) {
                    hasSeenSmartExplanation = true
                }
                AppHaptic.light()
            }
            .padding(.horizontal, AppSpacing.screenEdge)
            .padding(.bottom, AppSpacing.md)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    private var listContent: some View {
        VStack(spacing: 0) {
            if !isLargeText { listHeader }

            // ── Grouped sections  OR  filter-empty state ───────────────────────
            if isFilterEmpty && isLargeText {
                ScrollView {
                    largeTextHeader { listHeader }
                    filterEmptyState
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, AppSpacing.lg)
                }
            } else if isFilterEmpty {
                filterEmptyState
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    if isLargeText { largeTextHeader { listHeader } }
                    ForEach(MyDaySection.allCases, id: \.self) { section in
                        sectionContent(for: section)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .animation(AppMotion.standard, value: sortMode)
        .animation(AppMotion.standard, value: hasSeenSmartExplanation)
    }

    // MARK: - Section builder

    @ViewBuilder
    private func sectionContent(for section: MyDaySection) -> some View {
        let sectionItems = items(for: section)
        if !sectionItems.isEmpty {
            // Identify the top smart-sort pick: first unchecked ride in the
            // Anytime section while smart sort is active. UUID comparison is
            // O(1) and avoids any string parsing at render time.
            let topPickId: UUID? = (plannedDay == nil && sortMode == .smart && section == .anytime)
                ? sectionItems.first(where: { $0.type == .ride && !$0.isChecked })?.id
                : nil

            Section {
                if !collapsedSections.contains(section) {
                    ForEach(sectionItems) { item in
                        MyDayItemRow(
                            item:        item,
                            matchedRide: matchedRide(for: item),
                            isTopPick:   item.id == topPickId,
                            isMissed:    item.isMissed(now: clock),
                            now:         clock,
                            isPlannedAhead: plannedDay != nil,
                            opensOn:     allowsCheckOff ? nil : plannedDay?.shortLabel,
                            onToggle:    { withAnimation(AppMotion.quick) { handleToggle(item: item) }; AppHaptic.light() },
                            onSetTime:   { editingTimeItem = item },
                            onShowOnMap: item.rideId != nil && isItemMapVisible(item)
                                ? { showOnMap(item: item) }
                                : nil
                        )
                        .environment(waitTimeVM)
                        // ── Leading swipe: Done / Undo ─────────────────────────
                        // allowsFullSwipe: true so a full swipe completes or un-
                        // completes the item without having to reveal the button.
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            if allowsCheckOff {
                                Button {
                                    withAnimation(AppMotion.quick) { handleToggle(item: item) }
                                    AppHaptic.light()
                                } label: {
                                    if item.isChecked {
                                        Label("Undo", systemImage: "arrow.uturn.backward.circle.fill")
                                    } else {
                                        Label(item.type == .ride ? "Log" : "Done", systemImage: "checkmark.circle.fill")
                                    }
                                }
                                .tint(item.isChecked ? accentFill : AppColor.successFill)
                            }
                        }
                        // ── Trailing swipe: Delete + Set Time ──────────────────
                        // allowsFullSwipe: false on the trailing edge so Delete
                        // cannot be triggered by accident with a careless full swipe.
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            // Delete — destructive role applies the system red tint
                            // and positions it as the outermost trailing action.
                            Button(role: .destructive) {
                                withAnimation(AppMotion.standard) { handleDelete(item: item) }
                                AppHaptic.light()
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }

                            // Set Time — opens the same sheet as the context menu.
                            Button {
                                editingTimeItem = item
                                AppHaptic.selection()
                            } label: {
                                Label(
                                    item.scheduledTime == nil ? "Set Time" : "Change Time",
                                    systemImage: "clock"
                                )
                            }
                            .tint(accentFill)
                        }
                        .listRowInsets(
                            EdgeInsets(top: 4, leading: AppSpacing.screenEdge,
                                       bottom: 4, trailing: AppSpacing.screenEdge)
                        )
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                    // .onDelete keeps edit-mode delete (red minus circles) working
                    // even though trailing swipe is now handled by .swipeActions above.
                    .onDelete(perform: { offsets in
                        deleteFromSection(offsets: offsets, sectionItems: sectionItems)
                    })
                }
            } header: {
                SectionHeaderView(
                    section:     section,
                    itemCount:   sectionItems.count,
                    isCollapsed: collapsedSections.contains(section)
                ) {
                    toggleSection(section)
                }
                // Override the default list section header background.
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            }
        }
    }

    // MARK: - Filtered + sorted items per section

    private func items(for section: MyDaySection) -> [MyDayItem] {
        // The filter and sort menus are Today's; a planned day shows everything, in the
        // order it was added.
        let filtered = dayItems.filter { $0.section == section && (plannedDay != nil || filterMatches($0)) }

        if section != .anytime {
            // Timed sections — primary sort is always the user's scheduled time.
            // Sort modes are not applied here: an explicit time slot is the user's
            // own intent and overriding it would break morning/afternoon/evening plans.
            return filtered.sorted {
                guard let a = $0.scheduledTime, let b = $1.scheduledTime else {
                    return $0.scheduledTime != nil // timed items bubble up
                }
                return a < b
            }
        }

        if plannedDay != nil { return filtered }

        // Anytime — apply selected sort mode.
        switch sortMode {
        case .smart: return applySmartSort(to: filtered)
        case .wait:  return applyWaitSort(to: filtered)
        case .az:    return applyAlphaSort(to: filtered)
        }
    }

    // MARK: - Ride resolution

    /// Resolves a MyDayItem to its SwiftData Ride by matching rideId.
    /// Returns nil for non-ride items or when the ride is not yet seeded.
    /// Used to pass a typed Ride to liveState(matching:) rather than the
    /// unreliable string-based liveState(for: rideId) lookup.
    private func matchedRide(for item: MyDayItem) -> Ride? {
        guard let rideId = item.rideId else { return nil }
        return allRides.first { $0.id == rideId }
    }

    /// True when the item has a rideId that maps to a map-visible attraction
    /// (shouldAppearOnMap == true). Governs whether "Show on Map" is offered.
    ///
    /// • Ride items   — all have a mapPriority → button shown.
    /// • Show items   — only those with a map pin (e.g. Monsters, Inc. Laugh Floor).
    /// • Character items — all have mapPriority == nil → button hidden.
    /// • Free-form items — rideId is nil → caller's nil-guard already blocks this.
    private func isItemMapVisible(_ item: MyDayItem) -> Bool {
        guard let rideId = item.rideId else { return false }
        return RideMasterData.all.first { $0.stableID == rideId }?.shouldAppearOnMap == true
    }

    /// Reorders the Anytime section: rides first (open → short wait → no data → closed/down),
    /// non-rides appended after in original insertion order.
    private func applySmartSort(to items: [MyDayItem]) -> [MyDayItem] {
        let rideItems  = items.filter { $0.type == .ride }
        let otherItems = items.filter { $0.type != .ride }

        let sortedRides = rideItems.sorted { lhs, rhs in
            // Resolve via Ride model so liveState(matching:) can use name-based
            // alias matching rather than the unreliable rideId string lookup.
            let lState = matchedRide(for: lhs).flatMap { waitTimeVM.liveState(for: lhs, ride: $0) }
            let rState = matchedRide(for: rhs).flatMap { waitTimeVM.liveState(for: rhs, ride: $0) }

            // Open (rideable) rides before closed / down rides.
            let lOpen = lState?.status.isRideable == true
            let rOpen = rState?.status.isRideable == true
            if lOpen != rOpen { return lOpen }

            // Among open rides: shorter wait first.
            // Nil wait (no data yet) treated as 999 — sorts after any known wait.
            let lWait = lState?.waitMinutes ?? 999
            let rWait = rState?.waitMinutes ?? 999
            return lWait < rWait
        }

        return sortedRides + otherItems
    }

    /// Reorders by live wait time ascending. Rides with no data sort after known
    /// waits; non-ride items always appear after the ride block.
    private func applyWaitSort(to items: [MyDayItem]) -> [MyDayItem] {
        let rideItems  = items.filter { $0.type == .ride }
        let otherItems = items.filter { $0.type != .ride }

        let sortedRides = rideItems.sorted { lhs, rhs in
            let lWait = matchedRide(for: lhs)
                .flatMap { waitTimeVM.liveState(for: lhs, ride: $0)?.waitMinutes } ?? 999
            let rWait = matchedRide(for: rhs)
                .flatMap { waitTimeVM.liveState(for: rhs, ride: $0)?.waitMinutes } ?? 999
            return lWait < rWait
        }

        return sortedRides + otherItems
    }

    /// Reorders all items in the Anytime section alphabetically by title.
    private func applyAlphaSort(to items: [MyDayItem]) -> [MyDayItem] {
        items.sorted { $0.title.localizedCompare($1.title) == .orderedAscending }
    }

    private func filterMatches(_ item: MyDayItem) -> Bool {
        switch filter {
        case .all:       return true
        case .remaining: return !item.isChecked
        case .completed: return item.isChecked
        }
    }

    // MARK: - Section collapse

    private func toggleSection(_ section: MyDaySection) {
        withAnimation(AppMotion.standard) {
            if collapsedSections.contains(section) {
                collapsedSections.remove(section)
            } else {
                collapsedSections.insert(section)
            }
        }
        AppHaptic.selection()
    }

    // MARK: - Map handoff

    private func showOnMap(item: MyDayItem) {
        guard let rideId = item.rideId else { return }
        // The map only holds the selected park's pins.
        if let park = item.parkId.flatMap(Park.fromBackendId), park != selectedPark { selectedPark = park }
        coordinator.showOnMap(rideId: rideId)
        AppHaptic.light()
    }

    // MARK: - Stats row

    private var statsRow: some View {
        AdaptiveStack(stackedSpacing: AppSpacing.xs) {
            FlowRow(spacing: AppSpacing.sm) {
                statBubble(count: store.remainingCount(now: clock),
                           label: "remaining",
                           color: AppColor.textPrimary)
                statBubble(count: store.completedCount,
                           label: "done",
                           color: AppColor.success)
            }
            AdaptiveSpacer()
            if store.completedCount > 0 {
                Button {
                    withAnimation(AppMotion.standard) { store.clearCompleted() }
                    AppHaptic.light()
                } label: {
                    Text("Clear done")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColor.textTertiary)
                        .minimumTapArea()
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func statBubble(count: Int, label: String, color: Color) -> some View {
        HStack(spacing: 3) {
            Text("\(count)")
                .font(.subheadline.bold())
                .foregroundStyle(count == 0 ? AppColor.textTertiary : color)
                .contentTransition(.numericText())
                .animation(AppMotion.standard, value: count)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(AppColor.textSecondary)
        }
    }

    // MARK: - Filter-empty state

    /// Shown when the store has items but the active filter hides all of them.
    /// Gives the user a clear explanation and a one-tap escape back to "All".
    private var filterEmptyState: some View {
        VStack(spacing: AppSpacing.lg) {
            Image(systemName: filter == .remaining ? "checkmark.circle" : "circle.dashed")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(Color.accentColor.opacity(0.35))

            VStack(spacing: AppSpacing.xs) {
                Text(filter == .remaining ? "All done for now 🎉" : "Nothing checked off yet")
                    .font(.subheadline.bold())
                    .foregroundStyle(AppColor.textPrimary)

                Text(filter == .remaining
                     ? "Every item on your list is completed."
                     : "Tap the circle on any item to mark it done.")
                    .font(.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, isLargeText ? 0 : AppSpacing.xxl)
            }

            Button {
                withAnimation(AppMotion.standard) { filter = .all }
                AppHaptic.selection()
            } label: {
                Text("Show All")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, AppSpacing.xl)
                    .padding(.vertical, 9)
                    .background(Color.accentColor.opacity(0.10), in: Capsule())
                    .minimumTapArea()
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, AppSpacing.screenEdge)
        .transition(.opacity)
        .animation(AppMotion.standard, value: filter)
    }

    // MARK: - Empty state

    /// Shown when the store has no items at all.
    /// Surfaces Smart mode as a value prop alongside the add CTA.
    @ViewBuilder
    private var emptyState: some View {
        if isLargeText {
            // Taller than the screen, so it starts at the top and scrolls.
            ScrollView {
                largeTextHeader {
                    emptyStateContent
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, AppSpacing.lg)
                }
            }
        } else {
            emptyStateContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var emptyStateContent: some View {
        VStack(spacing: AppSpacing.lg) {
            Image(systemName: "list.bullet.clipboard")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(Color.accentColor.opacity(0.4))

            VStack(spacing: AppSpacing.sm) {
                Text("Build your day")
                    .font(.title3.bold())
                    .foregroundStyle(AppColor.textPrimary)

                VStack(spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.accentColor.opacity(0.7))
                        Text("Add rides and turn on Smart mode")
                            .font(.subheadline)
                            .foregroundStyle(AppColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // "recommendations" is wider than the screen at the largest text size.
                    Text("to get real-time suggestions.")
                        .font(.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, isLargeText ? 0 : AppSpacing.xxl)
            }

            Button {
                isAddingItem = true
            } label: {
                Label("Add Your First Item", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, AppSpacing.xl)
                    .padding(.vertical, 14)
                    .background(accentFill, in: Capsule())
            }
            .buttonStyle(.plain)

            Button("Browse rides, food, shows & shops") { isBrowsing = true }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .multilineTextAlignment(.center)
                .minimumTapArea()
                .buttonStyle(.plain)
        }
        .padding(.horizontal, AppSpacing.screenEdge)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        // Declaration order = left-to-right in the trailing area.
        // Filter (leftmost) → Sort (middle) → Add (rightmost).
        // Filter and sort work on live waits and check marks, so they are Today's only.
        if plannedDay == nil {
            ToolbarItem(placement: .navigationBarTrailing) { filterMenu }
            ToolbarItem(placement: .navigationBarTrailing) { sortMenu }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button {
                isAddingItem = true
            } label: {
                Image(systemName: "plus")
                    .font(.body.weight(.semibold))
                    .minimumTapArea()
            }
            .accessibilityLabel("Add item")
            .accessibilityIdentifier("parkio.myday.add")
        }
    }

    // MARK: - Filter menu

    /// Icon-only filter menu matching the All Attractions sort-menu pattern.
    /// The funnel icon fills when a non-All filter is active to signal state.
    private var filterMenu: some View {
        Menu {
            ForEach(MyDayFilter.allCases, id: \.rawValue) { option in
                Button {
                    withAnimation(AppMotion.standard) { filter = option }
                    AppHaptic.selection()
                } label: {
                    Label(
                        option.rawValue,
                        systemImage: filter == option ? "checkmark" : option.systemImage
                    )
                }
            }
        } label: {
            Label("Filter", systemImage: filter == .all
                  ? "line.3.horizontal.decrease.circle"
                  : "line.3.horizontal.decrease.circle.fill")
                .labelStyle(.iconOnly)
                .font(.body.weight(.medium))
                .foregroundStyle(Color.accentColor)
                .minimumTapArea()
        }
    }

    // MARK: - Sort menu

    /// Icon-only sort menu — identical visual language to the All Attractions page.
    private var sortMenu: some View {
        Menu {
            ForEach(SortMode.allCases) { mode in
                Button {
                    withAnimation(AppMotion.standard) { sortMode = mode }
                    AppHaptic.selection()
                } label: {
                    Label(
                        mode.rawValue,
                        systemImage: sortMode == mode ? "checkmark" : mode.systemImage
                    )
                }
            }
        } label: {
            Label("Sort", systemImage: "arrow.up.arrow.down")
                .labelStyle(.iconOnly)
                .font(.body.weight(.medium))
                .foregroundStyle(Color.accentColor)
                .minimumTapArea()
        }
    }

    // MARK: - RideLog bridge

    /// Every check-off and undo on the row. Call sites wrap it in `withAnimation`.
    private func handleToggle(item: MyDayItem) {
        MyDayRideLog.toggle(item, ride: matchedRide(for: item), store: store, context: modelContext)
    }

    // MARK: - Delete

    /// Every removal: trailing swipe, edit mode, deleting a day.
    private func handleDelete(item: MyDayItem) {
        MyDayRideLog.delete(item, store: store, context: modelContext)
    }

    private func deleteFromSection(offsets: IndexSet, sectionItems: [MyDayItem]) {
        let toDelete = offsets.map { sectionItems[$0] }
        withAnimation(AppMotion.standard) {
            for item in toDelete { handleDelete(item: item) }
        }
    }
}

private extension WaitTimeViewModel {
    /// Live data is loaded for one park at a time and matched by name, so another park's
    /// Space Mountain would answer for this one. An item from another park has no live state.
    func liveState(for item: MyDayItem, ride: Ride) -> LiveRideState? {
        if let parkId = item.parkId, parkId != activeParkId { return nil }
        return liveState(matching: ride)
    }
}

// MARK: - SmartExplanationCard

/// One-time inline education card explaining what Smart sort does.
/// Shown above the list when Smart is active and the user has not yet
/// dismissed it. Dismissed permanently via @AppStorage.
///
/// Design: no modal, no alert — inline only. Animates in from the top.
private struct SmartExplanationCard: View {

    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {

            // ── Header ─────────────────────────────────────────────────────────
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Text("Let us guide your day")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColor.textPrimary)
                Spacer()
            }

            // ── Body ───────────────────────────────────────────────────────────
            VStack(alignment: .leading, spacing: 6) {
                Text("Smart mode picks what to ride next based on:")
                    .font(.footnote)
                    .foregroundStyle(AppColor.textSecondary)

                VStack(alignment: .leading, spacing: 5) {
                    SmartBulletRow(label: "Wait time")
                    SmartBulletRow(label: "Distance")
                    SmartBulletRow(label: "Park timing")
                }
            }

            // ── Dismiss CTA ────────────────────────────────────────────────────
            HStack {
                Spacer()
                Button(action: onDismiss) {
                    Text("Got it")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, AppSpacing.lg)
                        .padding(.vertical, 7)
                        .background(Color.accentColor.opacity(0.10), in: Capsule())
                        .minimumTapArea()
                }
                .buttonStyle(.plain)
            }
        }
        .padding(AppSpacing.md)
        .background(Color.accentColor.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.15), lineWidth: 1)
        )
    }
}

/// A single bullet point row used inside SmartExplanationCard.
private struct SmartBulletRow: View {
    let label: String

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Color.accentColor.opacity(0.45))
                .frame(width: 4, height: 4)
            Text(label)
                .font(.footnote)
                .foregroundStyle(AppColor.textSecondary)
        }
    }
}

// MARK: - SectionHeaderView

private struct SectionHeaderView: View {
    let section:     MyDaySection
    let itemCount:   Int
    let isCollapsed: Bool
    let onTap:       () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: AppSpacing.sm) {
                FlowRow(spacing: AppSpacing.sm) {
                    // Section icon + title
                    HStack(spacing: 6) {
                        Image(systemName: section.systemImage)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(section.color)

                        Text(section.rawValue)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColor.textPrimary)
                    }

                    // Time range descriptor
                    HStack(spacing: AppSpacing.sm) {
                        Text("·")
                            .foregroundStyle(AppColor.textTertiary)
                        Text(section.timeRange)
                            .font(.caption)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }

                Spacer()

                // Item count badge
                Text("\(itemCount)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColor.textTertiary)
                    .monospacedDigit()

                // Collapse chevron
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColor.decoration)
                    .rotationEffect(isCollapsed ? .degrees(-90) : .zero)
                    .animation(AppMotion.standard, value: isCollapsed)
            }
            .padding(.horizontal, AppSpacing.screenEdge)
            .padding(.vertical, 10)
            .background(AppColor.background)
            .minimumTapArea()
        }
        .buttonStyle(.plain)
    }
}

// MARK: - MyDayItemRow

private struct MyDayItemRow: View {

    let item:        MyDayItem
    /// The SwiftData Ride resolved from item.rideId, or nil for non-ride items /
    /// items whose ride has not yet been seeded. Passed in from MyDayView which
    /// owns the @Query so the lookup is done once per row, not inside the row.
    var matchedRide: Ride?         = nil
    /// True when this row is the top smart-sort pick in the Anytime section.
    /// Defaults to false so all existing call sites compile without change.
    var isTopPick:   Bool          = false
    /// A past show or character item that was not marked done. Passed in (not read here)
    /// so the row redraws when the minute ticks over.
    var isMissed:    Bool          = false
    /// My Day's clock, for the same reason.
    var now:         Date          = MyDayClock.now
    /// On a day planned ahead: no live waits, because they would be today's.
    var isPlannedAhead: Bool       = false
    /// The day this item can be logged on ("Wed, Jan 6"), while that is still ahead.
    /// nil → it can be logged, and undone, now.
    var opensOn:     String?       = nil
    /// Logs a ride or marks anything else done, and undoes either.
    let onToggle:    () -> Void
    let onSetTime:   () -> Void
    let onShowOnMap: (() -> Void)?

    @Environment(MyDayStore.self)        private var store
    @Environment(WaitTimeViewModel.self) private var waitTimeVM
    @Environment(LocationService.self)   private var locationService
    @Environment(\.accentFill) private var accentFill
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var isLargeText: Bool { dynamicTypeSize.isAccessibilitySize }

    // MARK: - Live ride state

    /// Full live state for this item, or nil when the item has no matched Ride or
    /// live data has not yet arrived. Non-ride items always return nil.
    ///
    /// Uses liveState(matching: Ride) — name-based alias matching — instead of
    /// the unreliable liveState(for: rideId) string lookup that was missing hits.
    private var liveRideState: LiveRideState? {
        guard item.type == .ride, let ride = matchedRide else { return nil }
        return waitTimeVM.liveState(for: item, ride: ride)
    }

    /// Compact (label, color) pair derived from liveRideState.
    /// Covers all rideable and non-rideable states so nothing is silently hidden.
    private var liveStatusInfo: (label: String, color: Color)? {
        guard let state = liveRideState else { return nil }
        if isPlannedAhead {
            // The one thing today can say about another day, worded as today's.
            guard state.status == .refurbishment else { return nil }
            return ("Refurb today", AppColor.warning)
        }
        if state.status.isRideable {
            if let mins = state.waitMinutes {
                return (mins == 0 ? "Walk-on" : "\(mins) min", state.waitColor)
            }
            return ("Open", AppColor.success)
        }
        // Non-rideable: use the canonical display label from the model.
        // "Down" gets the error color; every other non-rideable state (Closed,
        // Temporarily Closed, etc.) gets the muted tertiary color.
        let label = state.status.displayLabel
        let color: Color = label.localizedCaseInsensitiveCompare("Down") == .orderedSame
            ? AppColor.error
            : AppColor.textTertiary
        return (label, color)
    }

    // MARK: - Reasoning text (top pick only)

    /// Compact dot-separated explanation of why this ride is the current top pick.
    /// Only populated when isTopPick is true and live data is available.
    ///
    /// Token assembly (up to 2 tokens):
    ///   1. Status/wait — derived from liveRideState:
    ///        walk-on (0 min) → "Walk-on"
    ///        1–N min         → "N min"
    ///        open, no data   → "Open"
    ///        not rideable    → displayLabel (e.g. "Closed", "Down")
    ///   2. Nearby — added when the user's GPS fix puts them within 400 m:
    ///        < 400 m         → "Nearby"
    ///
    /// The live status chip on the right edge of the row already shows the
    /// raw label ("8 min"). The reasoning line provides the *narrative* context —
    /// "8 min · Nearby" reads as "it's fast and close", which is the actual insight.
    private var reasoningText: String? {
        guard isTopPick else { return nil }

        var tokens: [String] = []

        // Token 1: live status / wait time
        if let state = liveRideState {
            if state.status.isRideable {
                if let mins = state.waitMinutes {
                    tokens.append(mins == 0 ? "Walk-on" : "\(mins) min")
                } else {
                    tokens.append("Open")
                }
            } else {
                tokens.append(state.status.displayLabel)
            }
        }

        // Token 2: nearby — requires a GPS fix and a known map coordinate.
        // MapCoordinateService.shared is a singleton (no environment plumbing needed).
        if let userLoc = locationService.userLocation,
           let rideId  = item.rideId,
           let parkId  = item.parkId,
           let ann     = MapCoordinateService.shared.annotation(forRideId: rideId, parkId: parkId) {
            let dist = userLoc.distance(from: CLLocation(latitude: ann.latitude, longitude: ann.longitude))
            if dist < 400 { tokens.append("Nearby") }
        }

        return tokens.isEmpty ? nil : tokens.joined(separator: " · ")
    }

    // MARK: - Body

    var body: some View {
        Group {
            if isLargeText {
                // The icon and the check go above, so the words get the full width.
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    HStack {
                        logIcon
                        Spacer(minLength: 0)
                        checkButton
                    }
                    textColumn
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: AppSpacing.md) {
                    logIcon
                    textColumn
                    Spacer(minLength: 0)
                    liveStatusChip   // ride items only
                    checkButton
                }
            }
        }
        .padding(AppSpacing.md)
        .background(AppColor.card)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 3, x: 0, y: 1)
        // Done and missed rows are told apart by the grey, struck-through title. Fading the
        // whole row on top of that left "Logged" and "Undo" too faint to read.
        .animation(AppMotion.quick, value: item.isChecked)
        .animation(AppMotion.quick, value: isMissed)
        .animation(AppMotion.standard, value: isTopPick)
        // Long-press context menu
        .contextMenu {
            // Show on Map — ride items with a map coordinate only.
            if let showOnMap = onShowOnMap, !item.isChecked {
                Button(action: showOnMap) {
                    Label("Show on Map", systemImage: "map")
                }
            }

            Button {
                onSetTime()
            } label: {
                Label(
                    item.scheduledTime == nil ? "Set Time" : "Change Time",
                    systemImage: "clock"
                )
            }

            if item.scheduledTime != nil {
                Button(role: .destructive) {
                    store.setScheduledTime(nil, alarmMinutesBefore: nil, for: item)
                } label: {
                    Label("Remove Time", systemImage: "clock.badge.xmark")
                }
            }
        }
    }

    @ViewBuilder
    private var logIcon: some View {
        // ── Type icon: tap to log the ride or mark the item done ───────────
        if opensOn == nil {
            Button(action: onToggle) { typeIcon }
                .buttonStyle(.plain)
                .accessibilityLabel(actionLabel)
                .accessibilityIdentifier("parkio.myday.log")
        } else {
            typeIcon.accessibilityHidden(true)
        }
    }

    private var textColumn: some View {
        // ── Text column ────────────────────────────────────────────────────
        VStack(alignment: .leading, spacing: 3) {
            // "Best now" badge — smart sort top pick only
            if isTopPick {
                Label("Best now", systemImage: "sparkles")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.accentColor.opacity(0.10), in: Capsule())
                    .transition(.opacity.combined(with: .scale(scale: 0.85, anchor: .leading)))
            }

            // Title
            Text(item.displayTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(item.isChecked || isMissed
                                 ? AppColor.textTertiary
                                 : AppColor.textPrimary)
                .strikethrough(item.isChecked, color: AppColor.textTertiary)
                .lineLimit(isLargeText ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)

            // Reasoning line — top pick only, ride items only
            if let text = reasoningText {
                Text(text)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.accentColor)
                    .lineLimit(isLargeText ? nil : 1)
                    .transition(.opacity)
            }

            // Subtitle row: type · land · time
            subtitleRow

            // Beside the title there is no room for it at the accessibility sizes.
            if isLargeText { liveStatusChip }

            actionRow
        }
    }

    @ViewBuilder
    private var checkButton: some View {
        // ── Check button ───────────────────────────────────────────────────
        // The same action as the icon, so VoiceOver reads only the icon.
        // A ride not logged yet has its "Log ride" button instead.
        if opensOn == nil && (!isRide || item.isChecked) {
            Button(action: onToggle) {
                Image(systemName: item.isChecked
                      ? "checkmark.circle.fill"
                      : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isChecked ? AppColor.success : AppColor.textTertiary)
                    .frame(minWidth: 32, minHeight: 44)
                    .contentShape(Rectangle().inset(by: -6))
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
            .animation(AppMotion.quick, value: item.isChecked)
        }
    }

    @ViewBuilder
    private var liveStatusChip: some View {
        if let (label, color) = liveStatusInfo {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(color.opacity(0.10), in: Capsule())
                .animation(AppMotion.quick, value: label)
        }
    }

    // MARK: - Logging

    private var isRide: Bool { item.type == .ride && matchedRide != nil }

    /// Done, and the ride's log has the visit. The visit may have been deleted in History.
    private var isLogged: Bool {
        guard item.isChecked, let ride = matchedRide else { return false }
        return MyDayRideLog.visit(for: item, ride: ride) != nil
    }

    private var actionLabel: String {
        if item.isChecked {
            return isRide ? "\(item.displayTitle), logged. Undo" : "\(item.displayTitle), done. Undo"
        }
        return isRide ? "Log \(item.displayTitle)" : "Mark \(item.displayTitle) done"
    }

    private var typeIcon: some View {
        ZStack {
            // No filled circle while it can't be tapped: that is what makes it look like a button.
            if opensOn == nil {
                Circle()
                    .fill(item.type.color.opacity(item.isChecked ? 0.06 : 0.12))
                    .frame(width: 40, height: 40)
            }
            Image(systemName: item.isChecked ? "checkmark" : item.type.systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(item.isChecked || opensOn != nil ? AppColor.textTertiary : item.type.color)
        }
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .animation(AppMotion.quick, value: item.isChecked)
    }

    /// Not a Label: inside a List row a Label can lose its text where the width is measured.
    private func iconText(_ text: String, _ systemImage: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
            Text(text)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(text)
    }

    /// Under the title: log the ride (or undo it) and find it on the map.
    @ViewBuilder
    private var actionRow: some View {
        if let opensOn, isRide {
            iconText("Log it on \(opensOn)", "calendar")
                .font(.caption)
                .foregroundStyle(AppColor.textSecondary)
                .accessibilityIdentifier("parkio.myday.logOpens")
        }
        // Side by side; what large text or a wait time leaves no room for goes on the next line.
        FlowRow(spacing: AppSpacing.lg, lineSpacing: AppSpacing.sm) { actions }
            .padding(.top, 3)
    }

    @ViewBuilder
    private var actions: some View {
        if opensOn == nil && isRide {
            if item.isChecked {
                HStack(spacing: AppSpacing.sm) {
                    Text(isLogged ? "Logged" : "Done")
                        .foregroundStyle(AppColor.textSecondary)
                        .accessibilityIdentifier("parkio.myday.logged")
                    Button(action: onToggle) {
                        Text("Undo")
                            .foregroundStyle(Color.accentColor)
                            .minimumTapArea()
                    }
                    .buttonStyle(.plain)
                    .accessibilityHidden(true)
                }
                .font(.caption.weight(.semibold))
            } else {
                Button(action: onToggle) {
                    iconText("Log ride", "checkmark")
                        .font(.caption.weight(.semibold))
                        .fixedSize(horizontal: !isLargeText, vertical: true)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(accentFill, in: Capsule())
                        .minimumTapArea()
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            }
        }
        if let showOnMap = onShowOnMap, !item.isChecked {
            Button(action: showOnMap) {
                iconText("Show on Map", "map")
                    .font(.caption.weight(.medium))
                    .fixedSize(horizontal: !isLargeText, vertical: true)
                    .foregroundStyle(Color.accentColor)
                    .minimumTapArea()
            }
            .buttonStyle(.plain)
        }
        if let alarm = alarmState {
            Button(action: onSetTime) {
                iconText(alarm.text, alarm.icon)
                    .font(.caption.weight(.medium))
                    .fixedSize(horizontal: !isLargeText, vertical: true)
                    .foregroundStyle(Color.accentColor)
                    .minimumTapArea()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(alarm.spoken)
            .accessibilityIdentifier("parkio.myday.rowAlarm")
        }
    }

    /// The alarm button under an item whose time is still to come: none yet, when it
    /// rings, or that the iPhone doesn't have it.
    private var alarmState: (text: String, icon: String, spoken: String)? {
        // `now` can be up to a minute old. An alarm that has just rung is gone, not off.
        let now = max(now, MyDayClock.now)
        guard let alarms = store.alarms, !item.isChecked, let time = item.scheduledTime, time > now else { return nil }
        guard let alarm = item.alarm, alarm.date > now else {
            return ("Alarm", "bell", "Set an alarm for \(item.displayTitle)")
        }
        guard alarms.confirmed.contains(item.id) else {
            return ("Alarm off", "bell.slash", "The alarm for \(item.displayTitle) is off")
        }
        let clock = MyDayItem.clock(alarm.date, in: item.timeZone)
        return (clock, "bell.fill", "Alarm for \(item.displayTitle) at \(clock)")
    }

    @ViewBuilder
    private var subtitleRow: some View {
        // Wraps when the kind, the land and the time don't fit in one line.
        FlowRow(spacing: 4, lineSpacing: 2) {
            // Type label
            Text(item.type.label)
                .foregroundStyle(AppColor.textTertiary)

            // Land / location
            if let land = item.land, !land.isEmpty {
                Text("· \(land)").foregroundStyle(AppColor.textTertiary)
            }

            // Scheduled time
            if let time = item.formattedTime {
                HStack(spacing: 4) {
                    Text("·").foregroundStyle(AppColor.textTertiary)
                    Image(systemName: "clock")
                    Text(time)
                }
                .foregroundStyle(AppColor.textSecondary)
            }

            // A past show that was never marked done. Tapping the circle still completes it.
            if isMissed {
                Text("Missed")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppColor.textSecondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(AppColor.skeleton, in: Capsule())
                    .accessibilityIdentifier("parkio.myday.missed")
            }
        }
        .font(.caption)
        .lineLimit(isLargeText ? nil : 1)
    }
}

// MARK: - TimePickerSheet

/// Simple sheet for setting or changing an item's scheduled time and its alarm.
private struct TimePickerSheet: View {

    let item:   MyDayItem
    /// Called with the new time (or nil to clear) and the alarm's minutes before it.
    let onSave: (Date?, Int?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(MyDayStore.self) private var store

    @State private var selectedTime: Date
    @State private var alarm: Int?

    init(item: MyDayItem, onSave: @escaping (Date?, Int?) -> Void) {
        self.item   = item
        self.onSave = onSave
        // The wheel works on this phone's clock; a time planned at a park in another
        // time zone is shown as the same clock time (the store converts it back).
        let onThisClock = item.scheduledTime.flatMap { time in
            item.planDay == nil ? time
                : PlanDates.sameClockTime(as: time, from: item.timeZone, on: MyDayStore.todayKey, in: .current)
        }
        // Default to next round hour if no existing time; 9 AM on a day planned ahead.
        let fallback = item.planDay.flatMap { _ in PlanDates.date(MyDayStore.todayKey, hour: 9) }
        _selectedTime = State(initialValue: onThisClock ?? fallback ?? TimePickerSheet.defaultTime())
        _alarm = State(initialValue: item.alarmMinutesBefore)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AppSpacing.xl) {
                    // Item summary
                    HStack(spacing: AppSpacing.sm) {
                        ZStack {
                            Circle()
                                .fill(item.type.color.opacity(0.14))
                                .frame(width: 36, height: 36)
                            Image(systemName: item.type.systemImage)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(item.type.color)
                        }
                        Text(item.displayTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColor.textPrimary)
                        Spacer()
                    }
                    .padding(.horizontal)
                    .padding(.top)

                    Divider()

                    // Time picker
                    DatePicker(
                        "Scheduled time",
                        selection: $selectedTime,
                        displayedComponents: .hourAndMinute
                    )
                    .datePickerStyle(.wheel)
                    .labelsHidden()

                    if let alarms = store.alarms {
                        AlarmPicker(minutesBefore: $alarm, time: store.scheduledTime(selectedTime, for: item),
                                    zone: item.timeZone, alarms: alarms)
                            .padding(.horizontal)
                            .padding(.bottom)
                    }
                }
            }
            .navigationTitle(item.scheduledTime == nil ? "Set Time" : "Change Time")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(selectedTime, alarm)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
                // Only show "Remove" when there is an existing time to clear.
                if item.scheduledTime != nil {
                    ToolbarItem(placement: .bottomBar) {
                        Button(role: .destructive) {
                            onSave(nil, nil)
                            dismiss()
                        } label: {
                            Label("Remove Time", systemImage: "clock.badge.xmark")
                                .font(.subheadline.weight(.medium))
                        }
                    }
                }
            }
        }
        .presentationDetents([.fraction(0.72), .large])
        .presentationDragIndicator(.visible)
    }

    private static func defaultTime() -> Date {
        // Round up to the next half hour from now.
        let cal        = Calendar.current
        let now        = Date()
        var comps      = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let minute     = comps.minute ?? 0
        comps.minute   = minute < 30 ? 30 : 0
        if minute >= 30 { comps.hour = (comps.hour ?? 0) + 1 }
        comps.second   = 0
        return cal.date(from: comps) ?? now
    }
}

// MARK: - AddMyDayItemSheet

/// Bottom sheet for adding any item type to today's list or a planned day. Rides, shows
/// and characters come from a list of that kind; food takes a restaurant, a dish, or both,
/// and shopping takes a shop, something to buy, or both.
struct AddMyDayItemSheet: View {

    /// Called with the new item, and the planned day it goes on (nil → today).
    let onAdd: (MyDayItem, String?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(MyDayStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The park the lists show. Starts at the active or planned park.
    @State private var park:              Park
    @State private var day:               String?
    @State private var selectedType:      MyDayItemType = .ride
    @State private var title:             String        = ""
    @State private var location:          String        = ""
    @State private var detail:            String        = ""
    @State private var hasScheduledTime:  Bool          = false
    /// On this phone's clock. The store turns it into the park's time for a planned day.
    @State private var scheduledTime:     Date
    @State private var alarm:             Int?          = nil
    @State private var choice:            PlanChoice?   = nil
    @State private var showPicker:        Bool          = false

    init(park: Park, day: String? = nil, onAdd: @escaping (MyDayItem, String?) -> Void) {
        self.onAdd = onAdd
        _park = State(initialValue: park)
        _day  = State(initialValue: day)
        let nine = day.flatMap { _ in PlanDates.date(MyDayStore.todayKey, hour: 9) }
        _scheduledTime = State(initialValue: nine ?? Self.nextHalfHour())
    }

    private static func nextHalfHour() -> Date {
        let cal    = Calendar.current
        let now    = Date()
        var comps  = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let minute = comps.minute ?? 0
        comps.minute  = minute < 30 ? 30 : 0
        if minute >= 30 { comps.hour = (comps.hour ?? 0) + 1 }
        comps.second  = 0
        return cal.date(from: comps) ?? now
    }

    /// The list behind the picker row; nil for the free-form types.
    private var category: AttractionCategoryFilter? {
        switch selectedType {
        case .ride:      return .rides
        case .food:      return .dining
        case .show:      return .shows
        case .character: return .characters
        case .shopping:  return .shops
        case .note, .custom: return nil
        }
    }

    /// Food and shopping: a place from the list, a thing typed in, or both.
    private var takesAThing: Bool { selectedType == .food || selectedType == .shopping }

    private var hasTitle: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }

    private var canAdd: Bool {
        switch selectedType {
        case .ride, .show, .character: return choice != nil
        case .food, .shopping:         return choice != nil || hasTitle
        case .note, .custom:           return hasTitle
        }
    }

    var body: some View {
        NavigationStack {
            Form {

                // ── Type picker ──────────────────────────────────────────────
                Section {
                    typePicker
                } header: {
                    Text("What are you adding?")
                }

                // ── Details ──────────────────────────────────────────────────
                Section {
                    if let category {
                        Picker("Park", selection: $park) {
                            ForEach(Park.allCases) { Text($0.displayName).tag($0) }
                        }
                        pickerRow(category)
                    }

                    if selectedType == .food {
                        TextField("Food or drink (optional)", text: $title)
                            .accessibilityIdentifier("parkio.myday.food")
                    } else if selectedType == .shopping {
                        TextField("Something to buy (optional)", text: $title)
                            .accessibilityIdentifier("parkio.myday.buy")
                    } else if category == nil {
                        TextField(selectedType.titlePlaceholder, text: $title)
                    }

                    // Auto-filled land (read-only), or a place of the guest's own.
                    if let land = choice?.land {
                        LabeledContent("Land", value: land)
                    } else if category == nil || (takesAThing && choice == nil) {
                        TextField("Location (optional)", text: $location)
                    }
                    TextField("Notes (optional)", text: $detail)
                } header: {
                    Text("Details")
                }

                // ── Schedule ─────────────────────────────────────────────────
                Section {
                    if day != nil || !store.upcomingDays.isEmpty {
                        Picker("Day", selection: $day) {
                            Text("Today").tag(String?.none)
                            ForEach(dayChoices) { day in
                                Text("\(day.shortLabel) · \(day.park.shortName)").tag(String?.some(day.key))
                            }
                        }
                    }
                    Toggle("Set a time", isOn: $hasScheduledTime.animation(AppMotion.quick))

                    if hasScheduledTime {
                        DatePicker(
                            "Time",
                            selection: $scheduledTime,
                            displayedComponents: .hourAndMinute
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))

                        if let alarms = store.alarms {
                            let planned = store.plannedTime(
                                scheduledTime, parkId: category == nil ? nil : park.backendId, on: day)
                            AlarmPicker(minutesBefore: $alarm, time: planned.date, zone: planned.zone, alarms: alarms)
                        }
                    }
                } header: {
                    Text("Schedule")
                }
            }
            .navigationTitle("Add Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { commitAdd() }
                        .fontWeight(.semibold)
                        .disabled(!canAdd)
                }
            }
            .navigationDestination(isPresented: $showPicker) {
                PlanChoicePicker(park: park, category: category ?? .rides) { picked in
                    choice     = picked
                    showPicker = false
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        // Clear what was picked when the kind or the park changes.
        .onChange(of: selectedType) { _, _ in
            choice   = nil
            title    = ""
            location = ""
        }
        .onChange(of: park) { _, _ in choice = nil }
        // A planned day brings its own park, unless something is already picked.
        .onChange(of: day) { _, key in
            if choice == nil, let day = store.day(key) { park = day.park }
        }
    }

    /// Days to come, plus the one the sheet was opened for.
    private var dayChoices: [PlanDay] {
        let upcoming = store.upcomingDays
        guard let current = store.day(day), !upcoming.contains(current) else { return upcoming }
        return [current] + upcoming
    }

    private func pickerRow(_ category: AttractionCategoryFilter) -> some View {
        Button {
            showPicker = true
        } label: {
            HStack {
                Text(choice?.name ?? "Select a \(category.singular)…")
                    .foregroundStyle(choice == nil ? AppColor.textTertiary : AppColor.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColor.decoration)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("parkio.myday.select")
    }

    // ── Type grid ─────────────────────────────────────────────────────────────

    private var typePicker: some View {
        LazyVGrid(
            // Two in a row leaves room for "Food & Drink" at the accessibility sizes.
            columns: Array(repeating: GridItem(.flexible(), spacing: 10),
                           count: dynamicTypeSize.isAccessibilitySize ? 2 : 4),
            spacing: 10
        ) {
            ForEach(MyDayItemType.allCases) { type in
                TypeSelectionButton(
                    type:       type,
                    isSelected: selectedType == type
                ) {
                    withAnimation(AppMotion.quick) { selectedType = type }
                    AppHaptic.selection()
                }
            }
        }
        .listRowInsets(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
        .listRowBackground(Color.clear)
    }

    // ── Commit ────────────────────────────────────────────────────────────────

    private func commitAdd() {
        let trimmedDetail = detail.trimmingCharacters(in: .whitespaces)

        var item: MyDayItem
        if takesAThing, let category {
            guard let made = PlanCatalog.item(title, at: choice, category, location: location, park: park)
            else { return }
            item = made
        } else if let category, let choice {
            // rideId holds the stableID, so waits and "Show on Map" find the attraction.
            item = PlanCatalog.item(choice, category, park: park)
        } else {
            // Free-form — Note, Custom.
            let trimmedLocation = location.trimmingCharacters(in: .whitespaces)
            item      = MyDayItem(title: title.trimmingCharacters(in: .whitespaces), type: selectedType)
            item.land = trimmedLocation.isEmpty ? nil : trimmedLocation
        }
        item.detail        = trimmedDetail.isEmpty ? nil : trimmedDetail
        item.scheduledTime = hasScheduledTime ? scheduledTime : nil
        item.alarmMinutesBefore = hasScheduledTime ? alarm : nil
        onAdd(item, day)
        dismiss()
    }
}

// MARK: - TypeSelectionButton

private struct TypeSelectionButton: View {
    let type:       MyDayItemType
    let isSelected: Bool
    let action:     () -> Void

    @Environment(\.accentFill) private var accentFill
    /// 10 pt at the default text size.
    @ScaledMetric(relativeTo: .caption) private var labelSize: CGFloat = 10

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: type.systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : type.color)
                    .frame(width: 44, height: 44)
                    .background(
                        isSelected ? type.fill(accent: accentFill) : type.color.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )

                Text(type.label)
                    .font(.system(size: labelSize, weight: .medium))
                    .foregroundStyle(isSelected ? AppColor.textPrimary : AppColor.textSecondary)
                    .lineLimit(labelSize > 16 ? 2 : 1)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.75)
            }
        }
        .buttonStyle(.plain)
        .animation(AppMotion.quick, value: isSelected)
    }
}

// MARK: - MyDayItemType title placeholder

extension MyDayItemType {
    var titlePlaceholder: String {
        switch self {
        case .ride:      return "Ride name"
        case .food:      return "Food or restaurant name"
        case .show:      return "Show name"
        case .character: return "Character name"
        case .shopping:  return "Item or store"
        case .note:      return "Note"
        case .custom:    return "What do you want to do?"
        }
    }
}

// MARK: - Preview

#if DEBUG
import SwiftData

#Preview("My Day — with items") {
    let store = MyDayStore()

    // Morning rides
    var spaceMtn = MyDayItem(title: "Space Mountain", type: .ride,
                             land: "Tomorrowland", parkId: "magic-kingdom",
                             rideId: "mk|space-mountain")
    spaceMtn.scheduledTime = Calendar.current.date(bySettingHour: 9, minute: 30, second: 0, of: Date())
    store.add(spaceMtn)

    // Afternoon food + show
    var doleWhip = MyDayItem(title: "Dole Whip at Aloha Isle", type: .food,
                              land: "Adventureland")
    doleWhip.scheduledTime = Calendar.current.date(bySettingHour: 13, minute: 0, second: 0, of: Date())
    store.add(doleWhip)

    var parade = MyDayItem(title: "Festival of Fantasy Parade", type: .show)
    parade.scheduledTime = Calendar.current.date(bySettingHour: 15, minute: 0, second: 0, of: Date())
    store.add(parade)

    // Anytime (no time)
    store.add(MyDayItem(title: "Haunted Mansion", type: .ride,
                        land: "Liberty Square", parkId: "magic-kingdom",
                        rideId: "mk|haunted-mansion"))
    store.add(MyDayItem(title: "Sorcerer hat souvenir", type: .shopping))

    // Completed
    var done = MyDayItem(title: "Big Thunder Mountain", type: .ride, land: "Frontierland")
    done.isChecked = true
    done.scheduledTime = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date())
    store.add(done)

    let schema    = Schema([Ride.self, RideLog.self, WaitTimeCache.self])
    let container = try! ModelContainer(
        for: schema,
        configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    )
    return MyDayView(selectedPark: .constant(.magicKingdom))
        .environment(store)
        .environment(WaitTimeViewModel(container: container))
        .environment(AppNavigationCoordinator())
        .environment(LocationService())
        .modelContainer(container)
}

#Preview("My Day — empty") {
    let schema    = Schema([Ride.self, RideLog.self, WaitTimeCache.self])
    let container = try! ModelContainer(
        for: schema,
        configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    )
    return MyDayView(selectedPark: .constant(.magicKingdom))
        .environment(MyDayStore())
        .environment(WaitTimeViewModel(container: container))
        .environment(AppNavigationCoordinator())
        .environment(LocationService())
        .modelContainer(container)
}

#Preview("Add item sheet") {
    let schema    = Schema([Ride.self, RideLog.self, WaitTimeCache.self])
    let container = try! ModelContainer(
        for: schema,
        configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    )
    return AddMyDayItemSheet(park: .magicKingdom) { _, _ in }
        .environment(MyDayStore())
        .modelContainer(container)
}
#endif
