// FestivalItemJournal.swift — the guest's private notes on festival food and
// drink: Wished / Tasted / Favorite, a 1–5 rating, notes and photos.
//
// Everything stays on the phone (a JSON file plus photo files in Documents);
// nothing is sent anywhere. It is keyed by the festival item id below, not by
// position or booth number, so saved state survives a change to the menu data
// as long as the item keeps its id.

import Foundation
import SwiftUI
import UIKit

// MARK: - Item identity

extension HolidayFestivalBooth {

    /// The id a festival item is saved under: the item's own stable id from
    /// the menu data ("<booth-id>/<item-id>"), unique across the festival even
    /// when two booths sell an item with the same name.
    func itemID(for item: HolidayFestivalItem) -> String { item.id }
}

/// The keys saved state used before the full menus:
/// "festival-2026|<booth name>|<item name>", plus "|<location>" for an item
/// served at one of several locations (Joffrey's lattes).
enum FestivalLegacyKey {
    static let prefix = "festival-2026"

    static func make(booth: String, item: String, servedAt: String? = nil) -> String {
        var id = "\(prefix)|\(booth)|\(item)"
        if let servedAt, !servedAt.isEmpty { id += "|\(servedAt)" }
        return id
    }
}

// MARK: - Migration to the full-menu ids

/// Moves saved Wished / Tasted / Favorite / rating / notes / photos from the
/// old name-based keys onto the new item ids, matching booth and item by the
/// name the app used before (`legacyName`, `legacyID`).
enum FestivalJournalMigration {

    /// Old key → every new item id it now stands for. One old key can map to
    /// several new items; its state is then copied to each.
    static func mapping(booths: [HolidayFestivalBooth] = EpcotHolidayFestival.booths) -> [String: [String]] {
        var result: [String: [String]] = [:]
        for booth in booths {
            let boothName = booth.legacyName ?? booth.name
            for item in booth.items {
                guard let legacy = item.legacyID else { continue }   // new in the full menus
                // "name|servedAt": the name may itself contain no "|", the location may be empty.
                let name = legacy.components(separatedBy: "|").dropLast().joined(separator: "|")
                let servedAt = legacy.components(separatedBy: "|").last
                let key = FestivalLegacyKey.make(booth: boothName, item: name, servedAt: servedAt)
                result[key, default: []].append(item.id)
            }
        }
        return result
    }

    /// Copies each legacy entry onto its new ids. Never overwrites an entry
    /// already saved under a new id, never removes an old key (keys with no
    /// match, like the four items dropped from the menu, stay untouched), and
    /// is safe to run again.
    static func migrated(
        _ entries: [String: FestivalItemJournalEntry],
        mapping: [String: [String]] = FestivalJournalMigration.mapping()
    ) -> [String: FestivalItemJournalEntry] {
        var result = entries
        for (oldKey, newIDs) in mapping {
            guard let entry = entries[oldKey] else { continue }
            for id in newIDs where result[id] == nil {
                result[id] = entry
            }
        }
        return result
    }

    /// Old keys in `entries` that match no item in the new menus.
    static func unmatched(
        _ entries: [String: FestivalItemJournalEntry],
        mapping: [String: [String]] = FestivalJournalMigration.mapping()
    ) -> [String] {
        entries.keys.filter { $0.hasPrefix(FestivalLegacyKey.prefix + "|") && mapping[$0] == nil }.sorted()
    }
}

// MARK: - Entry

struct FestivalItemJournalEntry: Codable, Equatable, Sendable {
    var wished = false
    var tasted = false
    var favorite = false
    /// Stars 1…5 in half steps (4.5 is a real rating); nil when not rated.
    var rating: Double? = nil
    var notes = ""
    /// File names inside the store's photo folder.
    var photoFiles: [String] = []

    var isEmpty: Bool {
        !wished && !tasted && !favorite && rating == nil && notes.isEmpty && photoFiles.isEmpty
    }

    init(wished: Bool = false, tasted: Bool = false, favorite: Bool = false,
         rating: Double? = nil, notes: String = "", photoFiles: [String] = []) {
        self.wished = wished
        self.tasted = tasted
        self.favorite = favorite
        self.rating = rating
        self.notes = notes
        self.photoFiles = photoFiles
    }

    private enum CodingKeys: String, CodingKey {
        case wished, tasted, favorite, rating, notes, photoFiles
    }

    /// A rating saved before half stars is a whole number in the file; it still
    /// loads, as the same value.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        wished = try c.decodeIfPresent(Bool.self, forKey: .wished) ?? false
        tasted = try c.decodeIfPresent(Bool.self, forKey: .tasted) ?? false
        favorite = try c.decodeIfPresent(Bool.self, forKey: .favorite) ?? false
        if let saved = try? c.decodeIfPresent(Double.self, forKey: .rating) {
            rating = RatingText.clampedHalfStep(saved)
        } else if let saved = try? c.decodeIfPresent(Int.self, forKey: .rating) {
            rating = RatingText.clampedHalfStep(Double(saved))
        } else {
            rating = nil
        }
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        photoFiles = try c.decodeIfPresent([String].self, forKey: .photoFiles) ?? []
    }
}

// MARK: - Store

@Observable
@MainActor
final class FestivalItemJournalStore {

    /// Saved entries by festival item id. Entries with nothing in them are
    /// not kept.
    private(set) var entries: [String: FestivalItemJournalEntry] = [:]

    private let saveURL: URL
    let photosDirectory: URL
    private let defaults: UserDefaults

    /// Set once the move from name-based keys to the full-menu item ids has run.
    static let migratedFlagKey = "festivalJournalMigratedToItemIDs.v1"

    /// The URLs and defaults are only passed by tests, so they never touch the
    /// real journal.
    init(
        saveURL: URL = URL.documentsDirectory.appending(path: "FestivalItemJournal.json"),
        photosDirectory: URL = URL.documentsDirectory.appending(path: "FestivalPhotos", directoryHint: .isDirectory),
        defaults: UserDefaults = .standard
    ) {
        self.saveURL = saveURL
        self.photosDirectory = photosDirectory
        self.defaults = defaults
        load()
        migrateLegacyKeysIfNeeded()
    }

    /// One-time: copy state saved under the old keys onto the new item ids.
    /// A guest who later clears an item doesn't get the old state back,
    /// because the flag stops it running again.
    private func migrateLegacyKeysIfNeeded() {
        guard !defaults.bool(forKey: Self.migratedFlagKey) else { return }
        entries = FestivalJournalMigration.migrated(entries)
        save()
        defaults.set(true, forKey: Self.migratedFlagKey)
    }

    func entry(for id: String) -> FestivalItemJournalEntry {
        entries[id] ?? FestivalItemJournalEntry()
    }

    // MARK: Changes

    func setWished(_ value: Bool, for id: String)    { update(id) { $0.wished = value } }
    func setTasted(_ value: Bool, for id: String)    { update(id) { $0.tasted = value } }
    func setFavorite(_ value: Bool, for id: String)  { update(id) { $0.favorite = value } }

    func toggleWished(_ id: String)   { setWished(!entry(for: id).wished, for: id) }
    func toggleTasted(_ id: String)   { setTasted(!entry(for: id).tasted, for: id) }
    func toggleFavorite(_ id: String) { setFavorite(!entry(for: id).favorite, for: id) }

    /// Stars 1…5 in half steps; passing the current rating again clears it; 0, nil
    /// or anything that isn't a half step clears.
    func setRating(_ stars: Double?, for id: String) {
        let valid = stars.flatMap { DiningRatingSubmission.isValidStep($0) ? $0 : nil }
        update(id) { $0.rating = ($0.rating == valid) ? nil : valid }
    }

    func setNotes(_ notes: String, for id: String) { update(id) { $0.notes = notes } }

    // MARK: Photos

    /// Saves a photo for the item (downscaled JPEG). Returns false when the
    /// data isn't an image or can't be written.
    @discardableResult
    func addPhoto(_ data: Data, for id: String) -> Bool {
        guard let image = UIImage(data: data),
              let jpeg = Self.downscaled(image, maxDimension: 1600).jpegData(compressionQuality: 0.8)
        else { return false }
        do {
            try FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
            let file = UUID().uuidString + ".jpg"
            try jpeg.write(to: photosDirectory.appending(path: file), options: .atomic)
            update(id) { $0.photoFiles.append(file) }
            return true
        } catch {
            return false
        }
    }

    func removePhoto(_ file: String, for id: String) {
        update(id) { $0.photoFiles.removeAll { $0 == file } }
        // After a migration one photo file can belong to several items; only
        // delete it once nothing refers to it any more.
        let stillUsed = entries.values.contains { $0.photoFiles.contains(file) }
        if !stillUsed { try? FileManager.default.removeItem(at: photoURL(file)) }
    }

    func photoURL(_ file: String) -> URL { photosDirectory.appending(path: file) }

    private static func downscaled(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxDimension else { return image }
        let scale = maxDimension / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    // MARK: Persistence

    private func update(_ id: String, _ change: (inout FestivalItemJournalEntry) -> Void) {
        var entry = entries[id] ?? FestivalItemJournalEntry()
        change(&entry)
        entries[id] = entry.isEmpty ? nil : entry
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: saveURL, options: .atomic)
    }

    private func load() {
        guard let data = try? Data(contentsOf: saveURL),
              let decoded = try? JSONDecoder().decode([String: FestivalItemJournalEntry].self, from: data)
        else { return }
        entries = decoded
    }
}
