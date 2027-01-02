// UITestConfiguration.swift — test-only launch hooks, inert in shipping builds.
//
// A UI test needs a deterministic starting point. Driving Home's own controls
// would make the test depend on which park was last selected, whether the
// welcome banner is showing, and what "Best Next Ride" happens to be — none of
// which this test is about.
//
// So a launch argument puts the app on one known surface and nothing more. The
// whole type compiles to `false` outside DEBUG, so a shipping build cannot be
// steered by launch arguments even if someone passes them.

import Foundation

enum UITestConfiguration {

    /// True only in a DEBUG build launched by the UI test bundle.
    static var isRunningUITests: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-parkio-uitests")
        #else
        return false
        #endif
    }

    /// Minutes added to My Day's clock (`-parkio-clock-offset-minutes 60`), so a UI test can
    /// let a show go past without waiting. 0 unless set.
    static var clockOffsetMinutes: Int {
        guard isRunningUITests else { return 0 }
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-parkio-clock-offset-minutes"), i + 1 < args.count else { return 0 }
        return Int(args[i + 1]) ?? 0
    }

    /// Serve a fixed "Showtimes today" list (no network): one show matching a real
    /// attraction at +5, +65 and +125 minutes from launch.
    static var stubsShowtimes: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-stub-showtimes")
    }

    /// Keep My Day in this file (`-parkio-myday-file NAME`) instead of a new one per launch,
    /// so a UI test can close the app and find its list again. nil unless set.
    static var myDayFileName: String? {
        guard isRunningUITests else { return nil }
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-parkio-myday-file"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    /// My Day's alarms go to a stand-in in a UI test. `-parkio-real-alarms` uses the
    /// simulator's own, to hear and see one by hand.
    static var usesRealAlarms: Bool {
        isRunningUITests && ProcessInfo.processInfo.arguments.contains("-parkio-real-alarms")
    }

    /// The stand-in answers the permission question with no.
    static var refusesAlarms: Bool {
        isRunningUITests && ProcessInfo.processInfo.arguments.contains("-parkio-refuse-alarms")
    }

    /// Answer every ratings request from an in-memory stub instead of parkio.info.
    static var stubsRatings: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-stub-ratings")
    }

    /// Ask the question about old private stars (`-parkio-old-stars NAME`), keeping the
    /// answer under NAME so a UI test can close the app and open it again. nil unless set,
    /// and then no UI test sees the question.
    static var oldStarsSuite: UserDefaults? {
        guard stubsRatings else { return nil }
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-parkio-old-stars"), i + 1 < args.count else { return nil }
        return UserDefaults(suiteName: args[i + 1])
    }

    /// The stars that test asks about: one restaurant and one festival item, or none with
    /// `-parkio-no-old-stars`. nil outside such a test.
    static var sampleOldStars: OldStars? {
        guard oldStarsSuite != nil else { return nil }
        if ProcessInfo.processInfo.arguments.contains("-parkio-no-old-stars") { return OldStars() }
        return OldStars(festival: [EpcotHolidays2026.itemIDs.min() ?? "": 4], restaurants: ["ep-akershus": 4.5])
    }

    /// Have a complete sample festival on today (SampleFestival.swift), whatever the date.
    /// Also works without `-parkio-uitests`, to look at the festival screens by hand.
    static var runsSampleFestival: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-parkio-sample-festival")
        #else
        return false
        #endif
    }

    /// Open EPCOT's dining list on launch — the surface the Community
    /// regression test starts from. EPCOT because its venues are inside the
    /// 62-venue Community pilot; the other parks' dining is deliberately not.
    static var opensEpcotDiningList: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-open-epcot-dining")
    }

    /// Open Shopping on launch, for the park that is selected.
    static var opensShopping: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-open-shopping")
    }

    /// Open EPCOT's full attraction list on launch, the one with a chip per category.
    static var opensEpcotAttractions: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-open-epcot-attractions")
    }

    /// Select EPCOT and stay on Home — the surface Best Food Nearby lives on.
    /// Only the park is forced; the recommendations themselves come from
    /// DiningRecommendationService exactly as in production.
    static var selectsEpcotOnHome: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-select-epcot")
    }

    /// Open the Map tab on launch. Combine with `-parkio-select-epcot` to
    /// open EPCOT; otherwise the map stays on Magic Kingdom.
    static var opensMap: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-open-map")
    }

    /// Turn every Guest Services category on so the EPCOT screenshot shows
    /// those pins. Production stays off until the guest opens Services.
    static var showsServicePins: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-show-services")
    }

    /// Dining UI tests were written without a GPS fix. CI now grants location
    /// to the simulator, and a live fix refreshes Home while those tests tap.
    static var suppressesLocationHold: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-suppress-location")
    }

    /// Land on the Map tab with EPCOT selected — the surface the EPCOT map
    /// regression tests start from.
    static var opensEpcotMap: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-open-epcot-map")
    }

    /// Go to the Map tab and "Show on Map" L'Artisan des Glaces (EPCOT dining),
    /// through the same hand-off Home and My Day use — the path that used to
    /// open the ride sheet, with Log Ride and a stuck "Loading…", for a restaurant.
    static var showsEpcotDiningOnMap: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-show-epcot-dining-on-map")
    }

    /// Open the Log Park Day sheet directly on launch (Magic Kingdom pre-selected).
    /// Used by LogParkDayUITests to reach the sheet without driving Home UI.
    static var opensLogParkDaySheet: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-open-log-park-day")
    }

    /// Open the Log Park Day sheet with NO persisted active park — simulates
    /// a first-launch user who has never selected a park.
    static var opensLogParkDaySheetNoPark: Bool {
        isRunningUITests
            && ProcessInfo.processInfo.arguments.contains("-parkio-open-log-park-day-no-park")
    }
}
