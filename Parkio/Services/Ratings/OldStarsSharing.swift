// OldStarsSharing.swift — asks a guest, once, whether to share the star ratings saved in
// earlier versions.
//
// Those versions told guests that only they could see these stars, so they are sent only
// after a yes. A no, closing the question or quitting the app sends nothing, and the stars
// stay on the phone. Showing the question counts as asking, whatever comes next.
//
// The stars it asks about are noted on the first launch, before the guest can give a new
// rating, which is public by itself. A guest with none is never asked.

import SwiftUI

@Observable
@MainActor
final class OldStarsSharing {

    static let stateKey = "oldPrivateStars.v1"

    /// Drives the question's sheet.
    var isAsking = false
    /// What the question is about, or what is still to send after a yes.
    private(set) var stars = OldStars()

    private enum Phase: String, Codable { case toAsk, sending, done }
    private struct Saved: Codable {
        var phase: Phase
        var stars = OldStars()
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let server: LeftoverPrivateRatingsUpload.Server
    @ObservationIgnored private let sleep: (Duration) async throws -> Void

    init(
        defaults: UserDefaults = .standard,
        server: LeftoverPrivateRatingsUpload.Server = .live,
        sleep: @escaping (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.defaults = defaults
        self.server = server
        self.sleep = sleep
    }

    /// Runs on every launch. `canAsk` says whether the screen is free of other sheets.
    func start(found: OldStars, canAsk: @MainActor () -> Bool) async {
        NSLog("DIAG start phase=%@", saved.map { "\($0.phase)" } ?? "nil")
        if saved == nil {
            // An earlier 1.0.10 test build may have sent them already.
            let sent = defaults.bool(forKey: LeftoverPrivateRatingsUpload.uploadedFlagKey)
            save(sent || found.isEmpty ? Saved(phase: .done) : Saved(phase: .toAsk, stars: found))
        }
        guard let saved, saved.phase != .done else { return }
        stars = saved.stars
        try? await sleep(.seconds(2))

        if saved.phase == .sending {
            await send()
            return
        }

        // 1.0.9 shared some festival stars itself. This asks the server for this guest's
        // public ratings without naming any of the private ones.
        if !stars.festival.isEmpty {
            guard let mine = try? await server.myFestivalRatings() else { return }   // next launch
            for id in mine.keys { stars.festival[id] = nil }
            guard !stars.isEmpty else { return save(Saved(phase: .done)) }
            save(Saved(phase: .toAsk, stars: stars))
        }
        NSLog("DIAG readyToAsk count=%d", stars.count)
        while !canAsk() {
            try? await sleep(.seconds(1))
            if Task.isCancelled { return }
        }
        NSLog("DIAG asking")
        isAsking = true
    }

    /// The question is on screen: it won't come back, however the guest leaves it.
    func wasShown() { NSLog("DIAG wasShown"); save(Saved(phase: .done)) }

    /// Yes. What can't be sent now, offline for example, is sent on a later launch.
    func share() async {
        isAsking = false
        save(Saved(phase: .sending, stars: stars))
        await send()
    }

    /// No. Closing the sheet does the same.
    func keepPrivate() { isAsking = false }

    private func send() async {
        stars = await LeftoverPrivateRatingsUpload.send(stars, to: server, sleep: sleep) { left in
            save(Saved(phase: .sending, stars: left))
        }
        if stars.isEmpty { save(Saved(phase: .done)) }
    }

    // MARK: Saved state

    private var saved: Saved? {
        defaults.data(forKey: Self.stateKey).flatMap { try? JSONDecoder().decode(Saved.self, from: $0) }
    }

    private func save(_ state: Saved) {
        defaults.set(try? JSONEncoder().encode(state), forKey: Self.stateKey)
    }
}

// MARK: - On screen

extension View {
    /// Asks about the old stars over this view.
    func asksAboutOldStars(_ sharing: OldStarsSharing, journal: FestivalItemJournalStore,
                           dining: DiningRatingStore) -> some View {
        modifier(OldStarsQuestionModifier(sharing: sharing, journal: journal, dining: dining))
    }
}

private struct OldStarsQuestionModifier: ViewModifier {
    @Bindable var sharing: OldStarsSharing
    let journal: FestivalItemJournalStore
    let dining: DiningRatingStore

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $sharing.isAsking) {
                OldStarsQuestionView(
                    count: sharing.stars.count,
                    onShare: { Task { await sharing.share() } },
                    onKeep: { sharing.keepPrivate() }
                )
                .onAppear { sharing.wasShown() }
            }
            .task {
                // A UI test gets the question, with sample stars, only when it asks for it.
                if UITestConfiguration.isRunningUITests && UITestConfiguration.oldStarsSuite == nil { return }
                let found = UITestConfiguration.sampleOldStars
                    ?? OldStars(journal: journal.entries, dining: dining.ratings)
                await sharing.start(found: found, canAsk: Self.screenIsFree)
            }
    }

    /// The app is in front, with no alert or permission question over it and no sheet up.
    private static func screenIsFree() -> Bool {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        NSLog("DIAG scenes=%@ key=%@ presented=%@",
              UIApplication.shared.connectedScenes.map { "\($0.activationState.rawValue)" }.joined(separator: ","),
              "\(scene?.keyWindow != nil)", "\(String(describing: scene?.keyWindow?.rootViewController?.presentedViewController.map { type(of: $0) }))")
        guard let root = scene?.keyWindow?.rootViewController else { return false }
        return root.presentedViewController == nil
    }
}
