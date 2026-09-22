import Foundation
import Observation
import Photos
import UIKit

struct Shot: Identifiable, Codable, Hashable {
    let id: UUID
    let date: Date
    let pose: String
    let scene: String
    let filename: String
    var creditCharged: Bool? = nil
}

actor PhotoStorage {
    private var directory: URL {
        get throws {
            let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let folder = root.appendingPathComponent("CamBud", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return folder
        }
    }
    func load() throws -> [Shot] {
        let index = try directory.appendingPathComponent("shots.json")
        guard FileManager.default.fileExists(atPath: index.path) else { return [] }
        return try JSONDecoder().decode([Shot].self, from: Data(contentsOf: index))
    }
    func add(data: Data, pose: String, scene: String, creditCharged: Bool) throws -> Shot {
        let id = UUID()
        let shot = Shot(id: id, date: Date(), pose: pose, scene: scene, filename: "\(id).jpg", creditCharged: creditCharged)
        let folder = try directory
        let destination = folder.appendingPathComponent(shot.filename)
        var shots = try load()
        try data.write(to: destination, options: [.atomic, .completeFileProtection])
        shots.insert(shot, at: 0)
        do {
            try JSONEncoder().encode(shots).write(to: folder.appendingPathComponent("shots.json"), options: [.atomic, .completeFileProtection])
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
        return shot
    }
    func url(for shot: Shot) throws -> URL { try directory.appendingPathComponent(shot.filename) }
}

@MainActor @Observable
final class PhotoLibrary {
    let storage = PhotoStorage()
    var shots: [Shot] = []
    var message: String?
    var saving = false
    private(set) var loaded = false

    func load() async {
        do { shots = try await storage.load(); loaded = true }
        catch { message = "Your gallery could not be opened: \(error.localizedDescription)" }
    }
    func save(_ data: Data, pose: String, scene: String, creditCharged: Bool = false) async -> Shot? {
        saving = true
        defer { saving = false }
        do {
            let shot = try await storage.add(data: data, pose: pose, scene: scene, creditCharged: creditCharged)
            shots.insert(shot, at: 0)
            return shot
        } catch { message = "Photo was not saved. Check available storage and try again."; return nil }
    }
    func exportToPhotos(_ shot: Shot) async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            message = "Allow Photos access in Settings to save a copy. Your original remains in CamBud."
            return
        }
        do {
            let url = try await storage.url(for: shot)
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
            }
            message = "Saved to Photos."
        } catch { message = "Could not save to Photos: \(error.localizedDescription)" }
    }
}
