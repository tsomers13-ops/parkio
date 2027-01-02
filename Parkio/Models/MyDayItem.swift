// MyDayItem.swift — Model + store for the flexible My Day planning checklist.
//
// Architecture:
//   • MyDayItemType   — enum covering all park-day activity categories.
//   • MyDaySection    — grouping enum: Morning / Afternoon / Evening / Anytime.
//   • MyDayItem       — value type representing a single checklist entry.
//   • MyDayStore      — @Observable class owning the ordered item list and the
//                       days planned ahead (PlanDay.swift), persisted as JSON in
//                       the app's Documents directory.
//
// Persistence:
//   JSON file in Documents — chosen over SwiftData to avoid schema
//   coupling with the ride data models. The file survives app updates
//   and is excluded from iCloud backup by default (park-day ephemeral data).
//
// Injection:
//   Create once in ParkioApp, inject via .environment(myDayStore).
//   All consumers read @Environment(MyDayStore.self).

import SwiftUI

// MARK: - MyDayItemType

enum MyDayItemType: String, Codable, CaseIterable, Identifiable {
    case ride      = "ride"
    case food      = "food"
    case show      = "show"
    case character = "character"
    case shopping  = "shopping"
    case note      = "note"
    case custom    = "custom"

    var id: String { rawValue }

    // ── Display ──────────────────────────────────────────────────────────────

    var label: String {
        switch self {
        case .ride:      return "Ride"
        case .food:      return "Food & Drink"
        case .show:      return "Show"
        case .character: return "Character"
        case .shopping:  return "Shopping"
        case .note:      return "Note"
        case .custom:    return "Custom"
        }
    }

    var systemImage: String {
        switch self {
        case .ride:      return "ticket.fill"
        case .food:      return "fork.knife"
        case .show:      return "theatermasks.fill"
        case .character: return "person.crop.circle.fill"
        case .shopping:  return "bag.fill"
        case .note:      return "note.text"
        case .custom:    return "star.fill"
        }
    }

    /// Accent color used for the icon background and selected state.
    var color: Color {
        switch self {
        case .ride:      return Color.accentColor
        case .food:      return AppColor.waitOrange
        case .show:      return AppColor.purple
        case .character: return AppColor.pink
        case .shopping:  return AppColor.indigo
        case .note:      return AppColor.brandGoldDeep
        case .custom:    return AppColor.gray
        }
    }

    /// The same colour under a white icon, in both modes. A ride takes the app's accent.
    func fill(accent: Color) -> Color {
        switch self {
        case .ride:      return accent
        case .food:      return Color(hex: "#C24E00")
        case .show:      return Color(hex: "#9728D0")
        case .character: return AppColor.pinkFill
        case .shopping:  return Color(hex: "#5856D6")
        case .note:      return Color(hex: "#946C00")
        case .custom:    return AppColor.pinGray
        }
    }
}

// MARK: - MyDaySection

/// Time-based grouping for My Day checklist items.
/// Computed from MyDayItem.scheduledTime — items without a time fall into .anytime.
enum MyDaySection: String, CaseIterable, Hashable {
    case morning   = "Morning"
    case afternoon = "Afternoon"
    case evening   = "Evening"
    case anytime   = "Anytime"

    /// Short descriptor shown beneath the section title.
    var timeRange: String {
        switch self {
        case .morning:   return "Before 12 PM"
        case .afternoon: return "12 PM – 5 PM"
        case .evening:   return "After 5 PM"
        case .anytime:   return "No time set"
        }
    }

    var systemImage: String {
        switch self {
        case .morning:   return "sunrise.fill"
        case .afternoon: return "sun.max.fill"
        case .evening:   return "moon.stars.fill"
        case .anytime:   return "list.bullet"
        }
    }

    var color: Color {
        switch self {
        case .morning:   return AppColor.waitOrange
        case .afternoon: return AppColor.brandGoldDeep
        case .evening:   return AppColor.indigo
        case .anytime:   return AppColor.textSecondary
        }
    }
}

// MARK: - MyDayItem

/// A single entry in the My Day checklist.
/// Value type — mutations go through MyDayStore which handles persistence.
struct MyDayItem: Identifiable, Codable, Equatable {

    /// Stable UUID assigned on creation. Never changes.
    var id: UUID = UUID()

    /// Primary display text — ride name, show title, character name, etc.
    var title: String

    /// Category that drives the icon and color.
    var type: MyDayItemType

    /// Optional area string — land name, restaurant area, show venue, etc.
    var land: String?

    /// Backend park identifier — e.g. "magic-kingdom".
    /// Set for rides (via RidePickerView), shows, and character experiences
    /// (via MasterAttractionPickerView) so map cross-referencing works.
    var parkId: String?

    /// Stable attraction identifier.
    ///
    /// • Ride items    — stores the SwiftData `Ride.id`, which equals the
    ///                   RideMasterData stableID ("{Park.rawValue}|{land}|{name}").
    ///                   Used to resolve live wait times and map positions.
    ///
    /// • Show / Character items — stores the `MasterAttraction.stableID`
    ///   ("{Park.rawValue}|{land}|{name}") chosen in MasterAttractionPickerView.
    ///   Enables "Show on Map" for attractions where shouldAppearOnMap == true.
    ///
    /// Free-form items (food, shopping, note, custom) leave this nil.
    var rideId: String?

    /// Optional free-text detail — meeting time, reservation number, etc.
    var detail: String?

    /// Whether the item has been completed / checked off.
    var isChecked: Bool = false

    /// Timestamp used for "added X min ago" display and daily-reset detection.
    var addedAt: Date = Date()

    /// Optional scheduled start time for this activity.
    /// Determines which MyDaySection this item appears in.
    /// nil → .anytime section.
    var scheduledTime: Date? = nil

    /// Set only for festival shows and booths; names the festival it belongs to
    /// (FestivalShowtimes.showKey, boothKey). Stops the same showtime or booth being
    /// added twice, and marks the item for removal once that festival is over.
    var festivalKey: String? = nil

    /// Set only for a show added from "Showtimes today" on Home
    /// ("showtime:<park>:<entry id>:<ISO 8601 time>"). Stops the same show at the
    /// same time being added twice. Optional, so lists saved before it existed still load.
    var showtimeKey: String? = nil

    /// The date this item is planned for ("2027-01-06", see PlanDay), or nil for
    /// the running Today list. Optional, so lists saved before it existed still load.
    var planDay: String? = nil

    /// The park's time zone for an item planned ahead: its time is a clock time there.
    /// nil → the phone's own time zone, as on the Today list.
    var timeZoneID: String? = nil

    /// Ring this many minutes before `scheduledTime` (0 → at the time). nil → no alarm.
    /// See MyDayAlarms. Optional, so lists saved before it existed still load.
    var alarmMinutesBefore: Int? = nil
}

// MARK: - MyDayItem + section

extension MyDayItem {

    /// The time zone `scheduledTime` is read in.
    var timeZone: TimeZone { timeZoneID.flatMap(TimeZone.init(identifier:)) ?? .current }

    /// The time-based section this item belongs to.
    /// Computed from scheduledTime; items without a time are .anytime.
    var section: MyDaySection {
        guard let time = scheduledTime else { return .anytime }
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        let hour = calendar.component(.hour, from: time)
        switch hour {
        case 0..<12:  return .morning
        case 12..<17: return .afternoon
        default:      return .evening
        }
    }

    /// The title as shown: a show or character item saved with a long name such as
    /// "Main Street Philharmonic at Main Street, U.S.A." reads without the land.
    /// The saved title is not rewritten.
    var displayTitle: String {
        guard type == .show || type == .character,
              let park = ShowtimeMyDay.park(forBackendID: parkId)
        else { return title }
        return ShowtimeMyDay.cleanTitle(title, park: park)
    }

    /// A show or character item whose time is more than 30 minutes past and which is not
    /// done. It stops counting as remaining; it is neither checked nor deleted.
    func isMissed(now: Date = MyDayClock.now) -> Bool {
        guard type == .show || type == .character, !isChecked, let time = scheduledTime else { return false }
        return now.timeIntervalSince(time) > MyDayItem.missedGrace
    }

    static let missedGrace: TimeInterval = 30 * 60

    /// When checking this off counts as having happened: now, unless its planned day is
    /// already over, in which case its time on that day (noon when it has none).
    func visitDate(now: Date) -> Date {
        guard let planDay, planDay < PlanDates.key(for: now) else { return now }
        return scheduledTime ?? PlanDates.date(planDay, hour: 12, in: timeZone) ?? now
    }

    /// Formatted time string for display, e.g. "9:30 AM".
    var formattedTime: String? {
        scheduledTime.map { Self.clock($0, in: timeZone) }
    }

    /// A time the way this phone writes it, on the clock of `zone`.
    static func clock(_ date: Date, in zone: TimeZone) -> String {
        let fmt       = DateFormatter()
        fmt.timeZone  = zone
        fmt.dateStyle = .none
        fmt.timeStyle = .short
        return fmt.string(from: date)
    }
}

// MARK: - MyDayClock

/// "Now" for My Day's missed-show rule. The real clock, except that a UI-test launch
/// may shift it (`-parkio-clock-offset-minutes N`, DEBUG only) to see a show go past.
enum MyDayClock {
    static var now: Date {
        #if DEBUG
        return Date().addingTimeInterval(Double(UITestConfiguration.clockOffsetMinutes) * 60)
        #else
        return Date()
        #endif
    }
}

// MARK: - MyDayStore

@Observable
@MainActor
final class MyDayStore {

    // ── Every item, today's and planned — the source of truth ────────────────
    private(set) var allItems: [MyDayItem] = []

    // ── Days planned ahead, in date order ────────────────────────────────────
    private(set) var days: [PlanDay] = []

    /// Today's list: items without a date, plus anything planned for today's date.
    /// Home and the map read this, so a trip next week never shows up in today's plan.
    var items: [MyDayItem] {
        let today = Self.todayKey
        return allItems.filter { $0.planDay == nil || $0.planDay == today }
    }

    static var todayKey: String { PlanDates.key(for: MyDayClock.now) }

    // ── Persistence ───────────────────────────────────────────────────────────
    private let saveURL: URL
    /// Beside the item file, whose format is unchanged: "MyDayItems-days.json".
    private var daysURL: URL {
        saveURL.deletingLastPathComponent()
            .appending(path: saveURL.deletingPathExtension().lastPathComponent + "-days.json")
    }

    // MARK: Init

    /// The iPhone's alarms for these items. nil in previews and most tests: nothing rings.
    let alarms: MyDayAlarms?

    /// `saveURL` is only passed by tests, so they never touch the real list.
    init(saveURL: URL = MyDayStore.defaultSaveURL, alarms: MyDayAlarms? = nil) {
        self.saveURL = saveURL
        self.alarms = alarms
        load()
        syncAlarms()
    }

    /// Runs after every change. Also when the app comes to the front, because alarms can be
    /// allowed or turned off in Settings meanwhile.
    func syncAlarms() { alarms?.sync(allItems) }

    /// Documents/MyDayItems.json. A UI-test run that stubs showtimes uses a throwaway
    /// file instead, so tests start empty and never touch a real list (DEBUG only).
    nonisolated static var defaultSaveURL: URL {
        #if DEBUG
        if let name = UITestConfiguration.myDayFileName {
            return FileManager.default.temporaryDirectory.appending(path: "MyDayItems-uitest-\(name).json")
        }
        if UITestConfiguration.stubsShowtimes {
            return FileManager.default.temporaryDirectory.appending(path: "MyDayItems-uitest-\(UUID().uuidString).json")
        }
        #endif
        return URL.documentsDirectory.appending(path: "MyDayItems.json")
    }

    // MARK: - Computed properties

    /// Not done and not missed. A past show or character item stops counting.
    var remainingCount: Int { remainingCount(now: MyDayClock.now) }
    func remainingCount(now: Date) -> Int {
        items.filter { !$0.isChecked && !$0.isMissed(now: now) }.count
    }
    func missedCount(now: Date = MyDayClock.now) -> Int {
        items.filter { $0.isMissed(now: now) }.count
    }
    var completedCount: Int { items.filter {  $0.isChecked }.count }

    // MARK: - CRUD

    /// Append an item to today's list, or to a planned day.
    ///
    /// For a planned day, `scheduledTime` is taken as a clock time on this phone and
    /// becomes the same clock time at the park on that date.
    func add(_ item: MyDayItem, on day: String? = nil) {
        var item = item
        if let key = plannedKey(day) {
            let zone = parkZone(item.parkId, on: key)
            item.planDay = key
            item.timeZoneID = zone.identifier
            item.scheduledTime = item.scheduledTime.flatMap {
                PlanDates.sameClockTime(as: $0, from: .current, on: key, in: zone)
            }
            if !days.contains(where: { $0.key == key }) {
                insertDay(PlanDay(key: key, parkId: item.parkId ?? Park.magicKingdom.backendId))
            }
        }
        allItems.append(item)
        save()
    }

    /// Add a ride, show, character, restaurant or shop from anywhere in the app.
    /// False when it is already on that day.
    @discardableResult
    func add(_ target: PlanTarget, on day: String? = nil) -> Bool {
        guard !contains(target, on: day) else { return false }
        var item    = MyDayItem(title: target.name, type: target.type, land: target.land, parkId: target.parkId)
        item.rideId = target.stableID
        add(item, on: day)
        return true
    }

    func contains(_ target: PlanTarget, on day: String? = nil) -> Bool {
        items(on: day).contains { $0.rideId == target.stableID }
    }

    /// On today's list or on any day still to come.
    func isPlanned(_ target: PlanTarget) -> Bool {
        let today = Self.todayKey
        return allItems.contains { $0.rideId == target.stableID && ($0.planDay ?? today) >= today }
    }

    func remove(_ target: PlanTarget, on day: String? = nil) {
        let ids = Set(items(on: day).filter { $0.rideId == target.stableID }.map(\.id))
        allItems.removeAll { ids.contains($0.id) }
        save()
    }

    // MARK: Planned days

    /// The items of a planned day; nil or today's date gives today's list.
    func items(on day: String?) -> [MyDayItem] {
        guard let key = plannedKey(day) else { return items }
        return allItems.filter { $0.planDay == key }
    }

    /// nil for the Today list. Today's own date is the Today list too.
    private func plannedKey(_ day: String?) -> String? {
        day == Self.todayKey ? nil : day
    }

    var upcomingDays: [PlanDay] { days.filter { $0.key > Self.todayKey } }
    /// Most recent first.
    var pastDays: [PlanDay] { days.filter { $0.key < Self.todayKey }.reversed() }

    func day(_ key: String?) -> PlanDay? { days.first { $0.key == key } }

    /// Start planning a date. A date that is already there is left as it is, and
    /// today's date needs no plan of its own.
    func addDay(_ day: PlanDay) {
        guard plannedKey(day.key) != nil, !days.contains(where: { $0.key == day.key }) else { return }
        insertDay(day)
        save()
    }

    private func insertDay(_ day: PlanDay) {
        days.append(day)
        days.sort { $0.key < $1.key }
    }

    func setPark(_ park: Park, on key: String) {
        guard let index = days.firstIndex(where: { $0.key == key }) else { return }
        days[index].parkId = park.backendId
        save()
    }

    /// The trip moved: every item goes to the new date and keeps its clock time.
    /// When the new date already has a plan the two are joined.
    func moveDay(_ key: String, to newKey: String) {
        guard key != newKey, let old = day(key) else { return }
        let alreadyThere = Set(items(on: newKey).compactMap(\.rideId))
        allItems.removeAll { item in
            item.planDay == key && item.rideId.map(alreadyThere.contains) == true
        }
        for index in allItems.indices where allItems[index].planDay == key {
            let zone = allItems[index].timeZone
            allItems[index].planDay = newKey
            allItems[index].scheduledTime = allItems[index].scheduledTime.flatMap {
                PlanDates.sameClockTime(as: $0, from: zone, on: newKey, in: zone)
            }
        }
        days.removeAll { $0.key == key }
        if !days.contains(where: { $0.key == newKey }) {
            insertDay(PlanDay(key: newKey, parkId: old.parkId))
        }
        save()
    }

    /// Deletes a planned day and everything on it.
    func removeDay(_ key: String) {
        guard plannedKey(key) != nil else { return }
        days.removeAll { $0.key == key }
        allItems.removeAll { $0.planDay == key }
        save()
    }

    private func parkZone(_ parkId: String?, on key: String) -> TimeZone {
        (parkId.flatMap(Park.fromBackendId) ?? day(key)?.park)?.timeZone ?? .current
    }

    /// What `add` makes of a time picked on this phone's clock, and the clock it is read on.
    func plannedTime(_ time: Date, parkId: String?, on day: String?) -> (date: Date?, zone: TimeZone) {
        guard let key = plannedKey(day) else { return (time, .current) }
        let zone = parkZone(parkId, on: key)
        return (PlanDates.sameClockTime(as: time, from: .current, on: key, in: zone), zone)
    }

    // MARK: Showtimes today

    /// The same show at the same time already on the list from any source: the
    /// same showtime key, or a festival (or other) item with the same title
    /// (case-insensitive) and the same scheduled time.
    private func showtimeMatches(_ item: MyDayItem) -> (MyDayItem) -> Bool {
        { existing in
            if let key = item.showtimeKey, existing.showtimeKey == key { return true }
            guard let time = item.scheduledTime, existing.scheduledTime == time else { return false }
            // Old items may carry the long title; compare the shown names.
            return existing.displayTitle.caseInsensitiveCompare(item.displayTitle) == .orderedSame
        }
    }

    /// Add a show from "Showtimes today". False when it is already there.
    @discardableResult
    func addShowtime(_ item: MyDayItem) -> Bool {
        guard item.showtimeKey != nil, !containsShowtime(item) else { return false }
        allItems.append(item)
        save()
        return true
    }

    func containsShowtime(_ item: MyDayItem) -> Bool {
        items.contains(where: showtimeMatches(item))
    }

    /// Takes the show off My Day, including a festival item for the same show and time.
    func removeShowtime(_ item: MyDayItem) {
        allItems.removeAll(where: showtimeMatches(item))
        save()
    }

    // MARK: Festivals

    /// Add a festival show or booth. Does nothing unless its festival is on, or
    /// when the same showtime / booth is already on the list.
    @discardableResult
    func addFestivalItem(_ item: MyDayItem, now: Date = Date()) -> Bool {
        guard let key = item.festivalKey,
              Self.festival(forKey: key)?.isRunning(on: now) == true,
              !containsFestivalItem(key)
        else { return false }
        allItems.append(item)
        save()
        return true
    }

    func containsFestivalItem(_ key: String) -> Bool {
        items.contains { $0.festivalKey == key }
    }

    func removeFestivalItem(_ key: String) {
        allItems.removeAll { $0.festivalKey == key }
        save()
    }

    private static func festival(forKey key: String) -> Festival? {
        FestivalShowtimes.festivalID(forKey: key).flatMap { Festivals.festival(id: $0) }
    }

    /// Takes a festival's shows and booths off Today once that festival is over
    /// (midnight in Orlando): there is nothing left to go to. Runs when the list loads and
    /// whenever My Day appears. A day that was planned by date keeps what was on it.
    func pruneFestivalItems(now: Date = Date()) {
        func isOver(_ item: MyDayItem) -> Bool {
            guard item.planDay == nil, let key = item.festivalKey else { return false }
            return Self.festival(forKey: key)?.isOver(on: now) == true
        }
        guard allItems.contains(where: isOver) else { return }
        allItems.removeAll(where: isOver)
        save()
    }

    /// A restaurant, show or character added from the attraction list used to be saved
    /// as a ride. Give it its own kind. A checked item is left alone: its ride log is
    /// found through the item, and only a ride item looks for one.
    private func correctItemTypes() {
        var changed = false
        for index in allItems.indices where allItems[index].type == .ride && !allItems[index].isChecked {
            guard let id = allItems[index].rideId else { continue }
            let type = MyDayItemType.forAttraction(id)
            guard type != .ride else { continue }
            allItems[index].type = type
            changed = true
        }
        if changed { save() }
    }

    /// A dated item whose day is missing (its file was lost) gets the day back.
    private func restoreMissingDays() {
        for item in allItems {
            guard let key = item.planDay, !days.contains(where: { $0.key == key }) else { continue }
            insertDay(PlanDay(key: key, parkId: item.parkId ?? Park.magicKingdom.backendId))
        }
    }

    /// Remove a specific item.
    func remove(_ item: MyDayItem) {
        allItems.removeAll { $0.id == item.id }
        save()
    }

    /// Toggle the checked state for an item.
    func toggle(_ item: MyDayItem) {
        guard let idx = allItems.firstIndex(where: { $0.id == item.id }) else { return }
        allItems[idx].isChecked.toggle()
        save()
    }

    /// A time picked on this phone's clock, as the item gets it: the same clock time at its
    /// park on its own date, or today for an item without a date.
    func scheduledTime(_ time: Date, for item: MyDayItem) -> Date? {
        PlanDates.sameClockTime(as: time, from: .current, on: item.planDay ?? Self.todayKey, in: item.timeZone)
    }

    /// Update the time of an item, and its alarm. No time means no alarm either.
    /// `time` is a time on this phone's clock (see `scheduledTime(_:for:)`).
    func setScheduledTime(_ time: Date?, alarmMinutesBefore: Int?, for item: MyDayItem) {
        guard let idx = allItems.firstIndex(where: { $0.id == item.id }) else { return }
        allItems[idx].scheduledTime = time.flatMap { scheduledTime($0, for: allItems[idx]) }
        allItems[idx].alarmMinutesBefore = time == nil ? nil : alarmMinutesBefore
        save()
    }

    /// Remove today's completed items. Other days are untouched.
    func clearCompleted() {
        let done = Set(items.filter(\.isChecked).map(\.id))
        allItems.removeAll { done.contains($0.id) }
        save()
    }

    /// Remove everything on today's list (e.g. day reset). Other days are untouched.
    func clearAll() {
        let today = Set(items.map(\.id))
        allItems.removeAll { today.contains($0.id) }
        save()
    }

    // MARK: - Query helpers

    /// True when the given rideId is already on today's list (checked or not).
    func containsRide(_ rideId: String) -> Bool {
        items.contains { $0.rideId == rideId }
    }

    // MARK: - Persistence

    private func save() {
        if let data = try? JSONEncoder().encode(allItems) {
            try? data.write(to: saveURL, options: .atomic)
        }
        if let data = try? JSONEncoder().encode(days) {
            try? data.write(to: daysURL, options: .atomic)
        }
        syncAlarms()
    }

    private func load() {
        if let data = try? Data(contentsOf: daysURL),
           let decoded = try? JSONDecoder().decode([PlanDay].self, from: data) {
            days = decoded.sorted { $0.key < $1.key }
        }
        guard
            let data    = try? Data(contentsOf: saveURL),
            let decoded = try? JSONDecoder().decode([MyDayItem].self, from: data)
        else { return }
        allItems = decoded
        restoreMissingDays()
        correctItemTypes()
        pruneFestivalItems()
    }
}
