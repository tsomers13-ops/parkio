// CommunityRatingViewModel.swift — runtime state for one venue's Community Rating.
//
// Owns everything the Community section shows. Nothing here is persisted: the
// aggregate belongs to the server, the personal rating belongs to the server,
// and the anonymous credential belongs to the Keychain. Deliberately not
// SwiftData and deliberately not the private journal's UserDefaults — see
// CommunityRatingModels.swift for why those are different things.
//
// Two independent state machines rather than a pile of Booleans: what we know
// about the venue, and what the guest is doing about it.
//
// The one approved cross-system effect — a successful Community Rating
// implies a local visit — is NOT implemented here. `onSubmitSucceeded` is a
// plain closure the caller supplies; this type never touches SwiftData or
// the private journal directly, and never fires that closure except after a
// confirmed server success.

import Foundation
import Observation

@MainActor
@Observable
final class CommunityRatingViewModel {

    // MARK: - Load state

    enum LoadState: Equatable {
        case idle
        case loading
        /// Nobody has rated this venue. A fact, and NOT the same as `unavailable`.
        case zero
        case rated(CommunityRatingAggregate)
        /// Ratings could not be read. The section hides itself rather than
        /// claiming a restaurant has no fans.
        case unavailable
    }

    // MARK: - Form state

    enum FormState: Equatable {
        case closed
        case editing
        case submitting
        case success(DiningRatingWriteOutcome)
        case failure
    }

    private(set) var load: LoadState = .idle
    private(set) var form: FormState = .closed

    /// The short note shown on the screen the form returns to.
    ///
    /// Not part of `FormState`: the form pops and its `onDisappear` resets `form`
    /// to `.closed` before the screen behind it is visible again, so a message
    /// keyed on `form == .success` was cleared before anyone could read it.
    enum Confirmation: Equatable {
        case saved
        case updated
        case removed

        var text: String {
            switch self {
            case .saved:   return "Thanks, your rating is saved."
            case .updated: return "Rating updated."
            case .removed: return "Rating removed."
            }
        }
    }

    private(set) var confirmation: Confirmation?
    private var confirmationTask: Task<Void, Never>?
    /// How long the note stays up.
    static let confirmationDuration: Duration = .seconds(6)

    /// Why the last submission failed, in words a guest can act on.
    ///
    /// Kept beside `FormState` rather than inside it so the state machine stays
    /// the shape it already was — the sheet still asks "did it fail?" and now
    /// also "what should I say?".
    private(set) var formErrorMessage: String?

    /// The guest's own current rating, as the server knows it.
    private(set) var myRating: PersonalDiningRating?

    // Draft values while the sheet is open.
    var draftOverall: Double?
    var draftTaste: Double?
    var draftValue: Double?
    var draftQuality: Double?

    /// What is being rated: a restaurant, or a festival item.
    let target: RatingTarget
    var venueKey: String { target.key }

    /// Asked when the form opens for a guest with no community rating yet, so a
    /// festival item they already rated privately starts with that rating.
    var prefillOverall: (() -> Double?)?
    private let service: CommunityRatingService
    private var loadTask: Task<Void, Never>?
    private var hasLoaded = false

    /// Called once after every successful submit — create or update alike —
    /// so the caller can ensure the venue has a local visit recorded. Never
    /// called on failure. Deliberately a closure rather than a SwiftData
    /// dependency here: this type stays free of persistence concerns (see the
    /// header comment), and the caller (CommunityRatingSection) is where the
    /// Ride object and ModelContext already live.
    var onSubmitSucceeded: (() -> Void)?

    init(venueKey: String, service: CommunityRatingService) {
        self.target = .venue(venueKey)
        self.service = service
    }

    init(target: RatingTarget, service: CommunityRatingService) {
        self.target = target
        self.service = service
    }

    // No deinit cancellation: the load task captures self weakly, so it
    // cannot keep this alive, and `loadIfNeeded` is idempotent. A
    // MainActor-isolated deinit would not compile anyway.

    // MARK: - Derived

    var canSubmit: Bool {
        guard let draftOverall else { return false }
        return DiningRatingSubmission.isValidStep(draftOverall) && form != .submitting
    }

    var hasPersonalRating: Bool { myRating != nil }

    /// Only dimensions somebody actually answered. A dimension with count 0 is
    /// omitted rather than shown as 0.0.
    var visibleDimensions: [(name: String, average: Double, count: Int)] {
        guard case .rated(let aggregate) = load else { return [] }
        var rows: [(String, Double, Int)] = []
        if let taste = aggregate.tasteAverage, aggregate.tasteCount > 0 {
            rows.append(("Taste", taste, aggregate.tasteCount))
        }
        if let value = aggregate.valueAverage, aggregate.valueCount > 0 {
            rows.append(("Value", value, aggregate.valueCount))
        }
        if let quality = aggregate.qualityAverage, aggregate.qualityCount > 0 {
            rows.append(("Quality", quality, aggregate.qualityCount))
        }
        return rows.map { (name: $0.0, average: $0.1, count: $0.2) }
    }

    // MARK: - Loading

    /// Idempotent: SwiftUI recomputes bodies freely, and this must not turn
    /// that into a request per redraw.
    func loadIfNeeded() {
        guard !hasLoaded, loadTask == nil else { return }
        loadTask = Task { [weak self] in
            await self?.performLoad()
            self?.loadTask = nil
        }
    }

    private func performLoad() async {
        load = .loading
        do {
            // Public read: sends no credential and provisions none, so simply
            // opening a venue leaves the guest anonymous and uncookied.
            let aggregate = try await service.aggregate(for: target)
            guard !Task.isCancelled else { return }
            load = aggregate.hasRatings ? .rated(aggregate) : .zero
            hasLoaded = true

            // Only asks if a credential already exists; never creates one.
            myRating = try? await service.myRating(for: target)
        } catch {
            guard !Task.isCancelled else { return }
            load = .unavailable
            hasLoaded = true
        }
    }

    // MARK: - Form

    func openForm() {
        clearConfirmation()
        draftOverall = myRating?.overall ?? prefillOverall?()
        draftTaste = myRating?.taste
        draftValue = myRating?.value
        draftQuality = myRating?.quality
        formErrorMessage = nil
        form = .editing
    }

    func closeForm() { form = .closed }

    private func show(_ confirmation: Confirmation) {
        confirmationTask?.cancel()
        self.confirmation = confirmation
        confirmationTask = Task { [weak self] in
            try? await Task.sleep(for: Self.confirmationDuration)
            guard !Task.isCancelled else { return }
            self?.confirmation = nil
        }
    }

    private func clearConfirmation() {
        confirmationTask?.cancel()
        confirmationTask = nil
        confirmation = nil
    }

    /// Takes this guest's rating back (rides). The server's aggregate replaces what
    /// was showing; the rating is only considered gone once the server says so.
    func withdraw() async {
        guard target.isRide else { return }
        formErrorMessage = nil
        form = .submitting
        do {
            let aggregate = try await service.withdraw(for: target)
            if let aggregate { load = aggregate.hasRatings ? .rated(aggregate) : .zero }
            myRating = nil
            draftOverall = nil
            form = .success(.updated)
            show(.removed)
        } catch {
            let known = error as? CommunityRatingError
            formErrorMessage = failureMessage(for: known)
            form = .failure
        }
    }

    private func failureMessage(for known: CommunityRatingError?) -> String {
        // A festival item or ride whose route is down (or not deployed yet) says so
        // plainly rather than offering a retry that cannot work.
        if target.isFestivalItem, known == .serviceUnavailable {
            return "Ratings aren't available right now."
        }
        if target.isRide, known == .serviceUnavailable || known?.isUnknownVenue == true {
            return "Ratings aren't available right now."
        }
        return known?.userMessage ?? CommunityRatingError.writeFailed.userMessage
    }

    func submit() async {
        guard let overall = draftOverall else { return }
        formErrorMessage = nil
        form = .submitting
        // Whether this is a first rating, known before anything is sent. The ride
        // route answers 200 either way, so it cannot say.
        let hadRating = myRating != nil

        let submission = DiningRatingSubmission(
            overall: overall,
            taste: draftTaste,
            value: draftValue,
            quality: draftQuality
        )

        do {
            let result = try await service.submit(submission, for: target)

            // The server's aggregate is authoritative — never increment a count
            // locally, because an update must not add a vote and only the
            // server knows which case this was.
            if let aggregate = result.aggregate {
                load = aggregate.hasRatings ? .rated(aggregate) : .zero
            }
            myRating = result.rating
            // Captured from the response before any state is replaced, so a
            // first rating can never be announced as an update.
            let outcome: DiningRatingWriteOutcome = target.isRide
                ? (hadRating ? .updated : .created)
                : result.outcome
            form = .success(outcome)
            show(outcome == .created ? .saved : .updated)
            // Only on confirmed success — never on a failed or in-flight
            // submission. logVisitIfNeeded's own idempotent guard (not this
            // closure) is what keeps an update from inflating the visit count.
            onSubmitSucceeded?()
        } catch {
            // Selections are deliberately left intact so retry is one tap.
            //
            // A rate limit is reported as itself: "try again" with no waiting
            // advice would invite the guest to tap straight back into the same
            // limit. Nothing is retried here automatically.
            formErrorMessage = failureMessage(for: error as? CommunityRatingError)
            form = .failure
        }
    }
}
