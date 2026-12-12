import Foundation
import Observation

/// One local shelf per process. Windows observe this list, but edit independent
/// value copies of their studies. Only a deliberate Resume reads history.
@MainActor @Observable
public final class UserLibrary {
    public private(set) var favorites: Set<String>
    public private(set) var recents: [StudySnapshot]

    private let defaults: UserDefaults
    private let favoriteKey: String
    private let recentKey: String
    private let ids: Set<String>
    private static let limit = 20
    @ObservationIgnored private var pending: Task<Void, Never>?

    // Store each recent as a separate record. One incompatible or damaged
    // snapshot shouldn't make an entire reading history undecodable.
    private struct Record<Value: Codable>: Codable {
        let version: Int
        let value: Value

        static func read(_ data: Data) -> Value? {
            let decoder = JSONDecoder()
            if let record = try? decoder.decode(Self.self, from: data) {
                return record.version == 1 ? record.value : nil
            }
            // Accept unversioned values and upgrade on the next write.
            return try? decoder.decode(Value.self, from: data)
        }

        static func encode(_ value: Value) -> Data? {
            try? JSONEncoder().encode(Self(version: 1, value: value))
        }
    }

    public init(ids: Set<String>, defaults: UserDefaults = .standard, namespace: String = "StudyLibrary") {
        self.ids = ids
        self.defaults = defaults
        favoriteKey = namespace + ".favorites"
        recentKey = namespace + ".recents"
        let saved = defaults.data(forKey: favoriteKey).flatMap(Record<Set<String>>.read) ?? []
        favorites = saved.intersection(ids)
        var found = Set<String>()
        var history = [StudySnapshot]()
        for case let data as Data in defaults.array(forKey: recentKey) ?? [] {
            guard let study = Record<StudySnapshot>.read(data),
                  ids.contains(study.drugID), found.insert(study.drugID).inserted else { continue }
            history.append(study)
            if history.count == Self.limit { break }
        }
        recents = history
    }

    public func toggleFavorite(_ id: String) {
        guard ids.contains(id) else { return }
        if !favorites.insert(id).inserted { favorites.remove(id) }
        if let data = Record.encode(favorites) { defaults.set(data, forKey: favoriteKey) }
    }

    public func record(_ study: StudySnapshot) {
        guard ids.contains(study.drugID), recents.first != study else { return }
        var previous = recents.first
        previous?.molecule.camera = study.molecule.camera
        previous?.molecule.diagram = study.molecule.diagram
        previous?.readerAnchor = study.readerAnchor
        recents.removeAll { $0.drugID == study.drugID }
        recents.insert(study, at: 0)
        if recents.count > Self.limit { recents.removeLast() }
        // Coalesce gestures and scrolling. A discrete selection, including
        // the first entry into a study, is saved before leaving the screen.
        if previous == study {
            pending?.cancel()
            pending = Task { [weak self] in
                do { try await Task.sleep(for: .milliseconds(250)) }
                catch { return }
                self?.flush()
            }
        } else {
            flush()
        }
    }

    public func removeRecent(_ id: String) {
        recents.removeAll { $0.drugID == id }
        flush()
    }

    public func clearHistory() {
        recents.removeAll()
        flush()
    }

    public func flush() {
        pending?.cancel()
        pending = nil
        defaults.set(recents.compactMap(Record.encode), forKey: recentKey)
    }
}
