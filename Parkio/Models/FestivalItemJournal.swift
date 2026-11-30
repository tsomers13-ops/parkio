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

    /// The id a festival item is saved under: "festival-2026|<booth>|<item>",
    /// plus "|<location>" for an item served at one of several locations
    /// (Joffrey's lattes). Built only from the booth and item names, so it
    /// does not change when booths are reordered, renumbered or re-pinned.
    /// Unique across the festival: the same item name at two booths gets two ids.
    func itemID(for item: HolidayFestivalItem) -> String {
        FestivalItemID.make(booth: name, item: item.name, servedAt: item.servedAt)
    }
}

enum FestivalItemID {
    static let prefix = "festival-2026"

    static func make(booth: String, item: String, servedAt: String? = nil) -> String {
        var id = "\(prefix)|\(booth)|\(item)"
        if let servedAt { id += "|\(servedAt)" }
        return id
    }
}

// MARK: - Entry

struct FestivalItemJournalEntry: Codable, Equatable, Sendable {
    var wished = false
    var tasted = false
    var favorite = false
    /// Whole stars, 1…5; nil when not rated.
    var rating: Int? = nil
    var notes = ""
    /// File names inside the store's photo folder.
    var photoFiles: [String] = []

    var isEmpty: Bool {
        !wished && !tasted && !favorite && rating == nil && notes.isEmpty && photoFiles.isEmpty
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

    /// The URLs are only passed by tests, so they never touch the real journal.
    init(
        saveURL: URL = URL.documentsDirectory.appending(path: "FestivalItemJournal.json"),
        photosDirectory: URL = URL.documentsDirectory.appending(path: "FestivalPhotos", directoryHint: .isDirectory)
    ) {
        self.saveURL = saveURL
        self.photosDirectory = photosDirectory
        load()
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

    /// Stars 1…5; passing the current rating again clears it; 0 or nil clears.
    func setRating(_ stars: Int?, for id: String) {
        let valid = stars.flatMap { (1...5).contains($0) ? $0 : nil }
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
        try? FileManager.default.removeItem(at: photoURL(file))
        update(id) { $0.photoFiles.removeAll { $0 == file } }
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
