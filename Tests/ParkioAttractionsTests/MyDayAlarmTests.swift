// MyDayAlarmTests.swift — which alarms the iPhone holds after each change to My Day.

import XCTest
@testable import Parkio

@MainActor
final class MyDayAlarmTests: XCTestCase {

    private var url: URL!
    private var center: StubAlarmCenter!
    private var alarms: MyDayAlarms!
    private var store: MyDayStore!

    /// Always ahead of the clock, whatever year the suite runs in.
    private let tripKey = "\(Calendar(identifier: .gregorian).component(.year, from: Date()) + 1)-01-06"
    private let losAngeles = TimeZone(identifier: "America/Los_Angeles")!

    override func setUp() async throws {
        url = FileManager.default.temporaryDirectory.appending(path: "Alarm-\(UUID().uuidString).json")
        center = StubAlarmCenter()
        center.state = .allowed
        alarms = MyDayAlarms(center: center)
        store = MyDayStore(saveURL: url, alarms: alarms)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent()
            .appending(path: url.deletingPathExtension().lastPathComponent + "-days.json"))
    }

    private func inMinutes(_ minutes: Double) -> Date { Date().addingTimeInterval(minutes * 60) }

    /// On today's list, `minutes` from now.
    private func addLunch(inMinutes minutes: Double = 120, alarm: Int? = 0) -> MyDayItem {
        var item = MyDayItem(title: "Lunch", type: .food)
        item.scheduledTime = inMinutes(minutes)
        item.alarmMinutesBefore = alarm
        store.add(item)
        return item
    }

    func testAnAlarmIsSetForTheItemAndNamesItAndItsTime() async throws {
        let lunch = addLunch(alarm: 15)
        await alarms.settle()
        let alarm = try XCTUnwrap(center.held[lunch.id])
        XCTAssertEqual(alarm.date.timeIntervalSince(try XCTUnwrap(lunch.scheduledTime)), -15 * 60, accuracy: 1)
        XCTAssertEqual(alarm.name, "Lunch")
        XCTAssertEqual(alarm.time, lunch.formattedTime)
        XCTAssertEqual(alarms.confirmed, [lunch.id])
    }

    func testNoAlarmWithoutAChoiceOrOnceTheMomentHasPassed() async {
        _ = addLunch(alarm: nil)
        _ = addLunch(inMinutes: -5)
        _ = addLunch(inMinutes: 10, alarm: 30)
        await alarms.settle()
        XCTAssertTrue(center.held.isEmpty)
        XCTAssertTrue(alarms.confirmed.isEmpty)
    }

    func testAnUnrelatedChangeLeavesAnAlarmAlone() async {
        _ = addLunch()
        await alarms.settle()
        store.add(MyDayItem(title: "Churro", type: .food))
        store.syncAlarms()
        await alarms.settle()
        XCTAssertEqual(center.held.count, 1)
        XCTAssertEqual(center.scheduleCount, 1)
    }

    func testChangingTheTimeMovesTheAlarmAndRemovingItTakesTheAlarmOff() async throws {
        // On a planned day, so the new time is ahead whatever the clock says now.
        var lunch = MyDayItem(title: "Lunch", type: .food, parkId: "disneyland")
        lunch.scheduledTime = PlanDates.date(MyDayStore.todayKey, hour: 12, minute: 5)
        lunch.alarmMinutesBefore = 0
        store.add(lunch, on: tripKey)
        await alarms.settle()
        let one = try XCTUnwrap(PlanDates.date(MyDayStore.todayKey, hour: 13))
        store.setScheduledTime(one, alarmMinutesBefore: 10, for: lunch)
        await alarms.settle()
        XCTAssertEqual(center.held[lunch.id]?.date, PlanDates.date(tripKey, hour: 12, minute: 50, in: losAngeles))
        XCTAssertEqual(center.held.count, 1)

        store.setScheduledTime(nil, alarmMinutesBefore: 10, for: lunch)
        await alarms.settle()
        XCTAssertTrue(center.held.isEmpty)
        XCTAssertNil(store.allItems.first?.alarmMinutesBefore)
    }

    func testDoneOrDeletedItemsDoNotRingAndUndoBringsTheAlarmBack() async {
        let lunch = addLunch()
        store.toggle(lunch)
        await alarms.settle()
        XCTAssertTrue(center.held.isEmpty)
        store.toggle(lunch)
        await alarms.settle()
        XCTAssertEqual(Set(center.held.keys), [lunch.id])
        store.remove(lunch)
        await alarms.settle()
        XCTAssertTrue(center.held.isEmpty)
        XCTAssertTrue(alarms.confirmed.isEmpty)
    }

    /// 12:05 PM planned in Florida rings at 12:05 PM in California.
    func testAPlannedDayRingsOnTheParksClockAndMovesWithTheDay() async {
        var lunch = MyDayItem(title: "Lunch", type: .food, parkId: "disneyland")
        lunch.scheduledTime = PlanDates.date(MyDayStore.todayKey, hour: 12, minute: 5)
        lunch.alarmMinutesBefore = 0
        store.add(lunch, on: tripKey)
        await alarms.settle()
        XCTAssertEqual(center.held[lunch.id]?.date, PlanDates.date(tripKey, hour: 12, minute: 5, in: losAngeles))

        let nextDay = tripKey.replacingOccurrences(of: "-06", with: "-07")
        store.moveDay(tripKey, to: nextDay)
        await alarms.settle()
        XCTAssertEqual(center.held.mapValues(\.date),
                       [lunch.id: PlanDates.date(nextDay, hour: 12, minute: 5, in: losAngeles)!])

        store.removeDay(nextDay)
        await alarms.settle()
        XCTAssertTrue(center.held.isEmpty)
    }

    func testARefusedPermissionSetsNothingUntilItIsAllowed() async {
        center.state = .notAsked
        center.refuses = true
        let lunch = addLunch()
        await alarms.settle()
        XCTAssertEqual(alarms.permission, .notAsked, "adding an item must not ask by itself")
        await alarms.askPermission()
        await alarms.settle()
        XCTAssertEqual(alarms.permission, .refused)
        XCTAssertTrue(center.held.isEmpty)

        // Turned on in Settings, then back to Parkio.
        center.state = .allowed
        store.syncAlarms()
        await alarms.settle()
        XCTAssertEqual(alarms.confirmed, [lunch.id])
    }

    func testAnAlarmTheIPhoneDidNotTakeIsNotConfirmed() async {
        center.failsToSchedule = true
        _ = addLunch()
        await alarms.settle()
        XCTAssertTrue(alarms.confirmed.isEmpty)
    }

    /// Opening Parkio while an alarm rings must not silence it.
    func testARingingAlarmIsLeftToRing() async throws {
        let lunch = addLunch(inMinutes: -0.5)
        try await center.schedule(try XCTUnwrap(lunch.alarm))
        store.syncAlarms()
        await alarms.settle()
        XCTAssertEqual(Set(center.held.keys), [lunch.id])
    }

    func testTheAlarmIsSavedAndListsFromBeforeAlarmsStillLoad() async throws {
        let lunch = addLunch(alarm: 30)
        await alarms.settle()
        XCTAssertEqual(MyDayStore(saveURL: url).allItems.first?.alarmMinutesBefore, 30)

        var saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [[String: Any]])
        saved[0]["alarmMinutesBefore"] = nil
        try JSONSerialization.data(withJSONObject: saved).write(to: url)
        let old = try XCTUnwrap(MyDayStore(saveURL: url).allItems.first)
        XCTAssertEqual(old.id, lunch.id)
        XCTAssertNil(old.alarm)
    }

    /// An item left on the list since yesterday gets today's date with its new time.
    func testANewTimeOnAnOldItemIsToday() throws {
        var lunch = MyDayItem(title: "Lunch", type: .food)
        lunch.scheduledTime = Date().addingTimeInterval(-24 * 3600)
        store.add(lunch)
        store.setScheduledTime(lunch.scheduledTime, alarmMinutesBefore: nil, for: lunch)
        XCTAssertEqual(PlanDates.key(for: try XCTUnwrap(store.items.first?.scheduledTime)), MyDayStore.todayKey)
    }

    func testTheUsageTextAppleRequiresIsThere() {
        XCTAssertFalse((Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") as? String ?? "").isEmpty)
    }
}
