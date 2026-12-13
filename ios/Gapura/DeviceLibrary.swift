import Combine
import Foundation

struct SavedDevice: Codable, Identifiable {
    let id: UUID
    let name: String
    let address: DeviceAddress
}

@MainActor
final class DeviceLibrary: ObservableObject {
    @Published private(set) var devices: [SavedDevice] = []
    @Published private(set) var unavailable = false

    private let file = URL.applicationSupportDirectory
        .appendingPathComponent("Gapura", isDirectory: true)
        .appendingPathComponent("devices.json")

    init() {
        load()
    }

    func load() {
        do {
            devices = try JSONDecoder().decode([SavedDevice].self, from: Data(contentsOf: file))
            unavailable = false
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            devices = []
            unavailable = false
        } catch {
            unavailable = true
        }
    }

    func save(id: UUID?, name: String, address: DeviceAddress) throws {
        var updated = devices
        if let id {
            guard let index = updated.firstIndex(where: { $0.id == id }) else {
                throw LibraryError.missingDevice
            }
            updated[index] = SavedDevice(id: id, name: name, address: address)
        } else {
            updated.append(SavedDevice(id: UUID(), name: name, address: address))
        }
        try persist(updated)
    }

    func remove(id: UUID) throws {
        try persist(devices.filter { $0.id != id })
    }

    private func persist(_ updated: [SavedDevice]) throws {
        guard !unavailable else { throw LibraryError.unavailable }

        var folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var resources = URLResourceValues()
        resources.isExcludedFromBackup = true
        try folder.setResourceValues(resources)

        let data = try JSONEncoder().encode(updated)
        try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        devices = updated
    }

    private enum LibraryError: Error {
        case unavailable
        case missingDevice
    }
}
