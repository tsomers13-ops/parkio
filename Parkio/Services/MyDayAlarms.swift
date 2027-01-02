// MyDayAlarms.swift — the alarm a guest can put on a My Day item that has a time.
//
// The choice lives on the item (`alarmMinutesBefore`). After every change to the list the
// store hands its items to `sync`, which compares the alarms they ask for with the ones
// the iPhone holds and adds, moves or cancels what differs. So editing, moving, checking
// off or deleting an item, by any route, needs no alarm code of its own.
//
// iOS 26 and later: AlarmKit, a real alarm that rings through silent mode and Focus until
// it is stopped. Earlier: a notification with a sound, which silent mode mutes.

import ActivityKit
import AlarmKit
import SwiftUI
import UserNotifications

/// One alarm, for one item.
struct MyDayAlarm: Equatable {
    /// The item's own id.
    let id: UUID
    /// A moment, not a clock time: a plan for Disneyland rings on Disneyland's clock.
    let date: Date
    let name: String
    /// When the item itself is, e.g. "12:05 PM".
    let time: String
}

extension MyDayItem {
    /// nil without an alarm, without a time, or once the item is done.
    var alarm: MyDayAlarm? {
        guard let alarmMinutesBefore, !isChecked, let scheduledTime, let formattedTime else { return nil }
        return MyDayAlarm(id: id, date: scheduledTime.addingTimeInterval(-60 * Double(alarmMinutesBefore)),
                          name: displayTitle, time: formattedTime)
    }
}

enum AlarmPermission { case notAsked, allowed, refused }

/// Where alarms are kept: the iPhone's alarms, its notifications, or a stand-in for tests.
@MainActor
protocol AlarmCenter {
    /// Rings with silent mode on.
    var ringsOnSilent: Bool { get }
    func permission() async -> AlarmPermission
    /// Shows the system's question if it was never answered.
    func askPermission() async -> AlarmPermission
    /// My Day's alarms the iPhone holds now, with their moments.
    func scheduled() async throws -> [UUID: Date]
    func schedule(_ alarm: MyDayAlarm) async throws
    func cancel(_ id: UUID)
}

// MARK: - MyDayAlarms

@Observable
@MainActor
final class MyDayAlarms {

    private(set) var permission: AlarmPermission = .notAsked
    /// Items whose alarm the iPhone has confirmed.
    private(set) var confirmed: Set<UUID> = []

    let ringsOnSilent: Bool
    @ObservationIgnored private let center: AlarmCenter
    @ObservationIgnored private var wanted: [UUID: MyDayAlarm] = [:]
    @ObservationIgnored private var hasChanges = false
    @ObservationIgnored private var work: Task<Void, Never>?

    init(center: AlarmCenter) {
        self.center = center
        ringsOnSilent = center.ringsOnSilent
    }

    /// Makes the iPhone's alarms match these items. Calls that come close together are
    /// joined, and never run side by side.
    func sync(_ items: [MyDayItem]) {
        wanted = Dictionary(items.compactMap(\.alarm).map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        startWork()
    }

    /// Asks the first time; after that the system answers without a question.
    func askPermission() async {
        permission = await center.askPermission()
        startWork()
    }

    /// Returns once every alarm asked for so far has been handled.
    func settle() async {
        await work?.value
    }

    private func startWork() {
        hasChanges = true
        guard work == nil else { return }
        work = Task {
            while hasChanges {
                hasChanges = false
                await apply(wanted)
            }
            work = nil
        }
    }

    private func apply(_ wanted: [UUID: MyDayAlarm]) async {
        permission = await center.permission()
        guard permission == .allowed else { confirmed = []; return }
        guard var held = try? await center.scheduled() else { return }

        // An alarm that is ringing now still matches its item, so it is left to ring.
        for (id, date) in held where !isSame(date, wanted[id]?.date) {
            center.cancel(id)
            held[id] = nil
        }
        for alarm in wanted.values where held[alarm.id] == nil && alarm.date > Date() {
            do {
                try await center.schedule(alarm)
                held[alarm.id] = alarm.date
            } catch {
                // Left out of `confirmed`, so its row says the alarm is off.
            }
        }
        confirmed = Set(held.keys)
    }

    private func isSame(_ a: Date, _ b: Date?) -> Bool {
        b.map { abs(a.timeIntervalSince($0)) < 1 } ?? false
    }
}

extension MyDayAlarms {
    /// The iPhone's own alarms. A UI test gets a stand-in, so no system question can show up.
    static func forThisPhone() -> MyDayAlarms {
        #if DEBUG
        if UITestConfiguration.isRunningUITests && !UITestConfiguration.usesRealAlarms {
            return MyDayAlarms(center: StubAlarmCenter(refuses: UITestConfiguration.refusesAlarms))
        }
        #endif
        if !ProcessInfo.processInfo.arguments.contains("-parkio-notification-alarms"), #available(iOS 26.0, *) { return MyDayAlarms(center: SystemAlarmCenter()) }
        return MyDayAlarms(center: NotificationAlarmCenter())
    }
}

// MARK: - iOS 26: AlarmKit

@available(iOS 26.0, *)
struct SystemAlarmCenter: AlarmCenter {

    nonisolated struct Details: AlarmMetadata {}

    let ringsOnSilent = true

    private func answer(_ state: AlarmManager.AuthorizationState) -> AlarmPermission {
        switch state {
        case .authorized:    return .allowed
        case .notDetermined: return .notAsked
        default:             return .refused
        }
    }

    func permission() async -> AlarmPermission { answer(AlarmManager.shared.authorizationState) }

    func askPermission() async -> AlarmPermission {
        guard let state = try? await AlarmManager.shared.requestAuthorization() else { return await permission() }
        return answer(state)
    }

    func scheduled() async throws -> [UUID: Date] {
        var result: [UUID: Date] = [:]
        for alarm in try AlarmManager.shared.alarms {
            // My Day only makes alarms for a fixed moment.
            if case .fixed(let date)? = alarm.schedule { result[alarm.id] = date }
        }
        return result
    }

    func schedule(_ alarm: MyDayAlarm) async throws {
        let title = LocalizedStringResource("\(alarm.name), \(alarm.time)")
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: title)
        } else {
            alert = AlarmPresentation.Alert(title: title, stopButton: AlarmButton(
                text: "Stop", textColor: .white, systemImageName: "stop.circle"))
        }
        let attributes = AlarmAttributes<Details>(presentation: AlarmPresentation(alert: alert),
                                                  metadata: Details(), tintColor: AppColor.brandGoldDeep)
        _ = try await AlarmManager.shared.schedule(
            id: alarm.id,
            configuration: .alarm(schedule: .fixed(alarm.date), attributes: attributes)
        )
    }

    func cancel(_ id: UUID) { try? AlarmManager.shared.cancel(id: id) }
}

// MARK: - Before iOS 26: a notification

struct NotificationAlarmCenter: AlarmCenter {

    private static let prefix = "myday.alarm."
    private static let dateKey = "date"
    /// The system keeps no strong reference to its delegate.
    private static let presenter = ForegroundPresenter()

    private var notifications: UNUserNotificationCenter { .current() }

    let ringsOnSilent = false

    init() { notifications.delegate = Self.presenter }

    func permission() async -> AlarmPermission {
        switch await notifications.notificationSettings().authorizationStatus {
        case .notDetermined: return .notAsked
        case .denied:        return .refused
        default:             return .allowed
        }
    }

    func askPermission() async -> AlarmPermission {
        _ = try? await notifications.requestAuthorization(options: [.alert, .sound])
        return await permission()
    }

    func scheduled() async throws -> [UUID: Date] {
        var result: [UUID: Date] = [:]
        for request in await notifications.pendingNotificationRequests() where request.identifier.hasPrefix(Self.prefix) {
            guard let id = UUID(uuidString: String(request.identifier.dropFirst(Self.prefix.count))),
                  let seconds = request.content.userInfo[Self.dateKey] as? TimeInterval else { continue }
            result[id] = Date(timeIntervalSince1970: seconds)
        }
        return result
    }

    func schedule(_ alarm: MyDayAlarm) async throws {
        let content = UNMutableNotificationContent()
        content.title = alarm.name
        content.body = "On your day at \(alarm.time)"
        content.sound = .default
        content.userInfo = [Self.dateKey: alarm.date.timeIntervalSince1970]

        // Date parts with their own time zone name one moment, wherever the phone is by then.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        var parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: alarm.date)
        parts.timeZone = .gmt
        parts.calendar = calendar
        try await notifications.add(UNNotificationRequest(
            identifier: Self.prefix + alarm.id.uuidString, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        ))
    }

    func cancel(_ id: UUID) {
        notifications.removePendingNotificationRequests(withIdentifiers: [Self.prefix + id.uuidString])
    }

    /// Without this, a notification that arrives while Parkio is open is not shown.
    private final class ForegroundPresenter: NSObject, UNUserNotificationCenterDelegate {
        func userNotificationCenter(
            _ center: UNUserNotificationCenter, willPresent notification: UNNotification
        ) async -> UNNotificationPresentationOptions {
            [.banner, .list, .sound]
        }
    }
}

// MARK: - Tests

#if DEBUG
/// Keeps alarms in memory. Nothing rings.
final class StubAlarmCenter: AlarmCenter {
    let ringsOnSilent = true
    var state: AlarmPermission = .notAsked
    var refuses: Bool
    private(set) var held: [UUID: MyDayAlarm] = [:]
    private(set) var scheduleCount = 0
    var failsToSchedule = false

    init(refuses: Bool = false) { self.refuses = refuses }

    func permission() async -> AlarmPermission { state }

    func askPermission() async -> AlarmPermission {
        if state == .notAsked { state = refuses ? .refused : .allowed }
        return state
    }

    func scheduled() async throws -> [UUID: Date] { held.mapValues(\.date) }

    func schedule(_ alarm: MyDayAlarm) async throws {
        struct Refused: Error {}
        if failsToSchedule || held[alarm.id] != nil { throw Refused() }
        held[alarm.id] = alarm
        scheduleCount += 1
    }

    func cancel(_ id: UUID) { held[id] = nil }
}
#endif
