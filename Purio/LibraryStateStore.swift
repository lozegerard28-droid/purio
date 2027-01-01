//
//  LibraryStateStore.swift
//  Purio
//
//  État compact de la photothèque enregistré d'un lancement à l'autre :
//  identifiants + empreintes, nombres et poids. Au démarrage suivant, Purio
//  compare simplement la photothèque à cet état pour repérer les photos
//  ajoutées, supprimées ou modifiées, sans lancer aucune analyse d'image.
//

import Foundation

/// Instantané persistant de la photothèque (Application Support/Purio/library-state.json).
struct LibraryStateSnapshot: Codable {
    var version: Int = 2
    var savedAt: Date
    var photoCount: Int
    var videoCount: Int
    var totalBytes: Int64
    var fingerprints: [String: String]
    /// Cache léger des tailles : identifiant → « date de modification arrondie|taille ».
    /// Il permet de ne pas relire les ressources Photos des éléments inchangés.
    var sizeCache: [String: String]? = nil
}

/// Différences entre la photothèque actuelle et le dernier état enregistré.
struct LibraryDiff {
    let added: [MediaItem]
    let removedIDs: Set<String>
    let modified: [MediaItem]
    let unchangedCount: Int

    var hasChanges: Bool { !added.isEmpty || !removedIDs.isEmpty || !modified.isEmpty }
}

final class LibraryStateStore {

    static let shared = LibraryStateStore()

    private let ioQueue = DispatchQueue(label: "com.anonymousdev-1.purio.libraryStateIO", qos: .utility)
    private let lock = NSLock()
    private var snapshot: LibraryStateSnapshot?
    private var loaded = false

    private init() {}

    private static var directoryURL: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return base.appendingPathComponent("Purio", isDirectory: true)
    }

    private static var fileURL: URL? {
        directoryURL?.appendingPathComponent("library-state.json")
    }

    /// Charge l'état enregistré (une seule fois, lecture très rapide).
    @discardableResult
    func loadSnapshot() -> LibraryStateSnapshot? {
        lock.lock()
        defer { lock.unlock() }
        if loaded { return snapshot }
        loaded = true
        guard let url = Self.fileURL, let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode(LibraryStateSnapshot.self, from: data) {
            snapshot = decoded
        }
        return snapshot
    }

    /// Cache des tailles enregistré au lancement précédent (lecture unique).
    var cachedSizeEntries: [String: String] { loadSnapshot()?.sizeCache ?? [:] }

    var lastSavedAt: Date? { loadSnapshot()?.savedAt }

    /// Compare la photothèque actuelle au dernier état enregistré.
    /// Synchrone et rapide (aucune image chargée) : à appeler hors thread principal.
    func diff(items: [MediaItem]) -> LibraryDiff {
        let previous = loadSnapshot()?.fingerprints ?? [:]
        var added: [MediaItem] = []
        var modified: [MediaItem] = []
        var unchanged = 0
        var seen = Set<String>()
        seen.reserveCapacity(items.count)
        for item in items {
            seen.insert(item.id)
            let fingerprint = item.analysisFingerprint
            if let old = previous[item.id] {
                if old == fingerprint {
                    unchanged += 1
                } else {
                    modified.append(item)
                }
            } else {
                added.append(item)
            }
        }
        let removed = Set(previous.keys.filter { !seen.contains($0) })
        return LibraryDiff(added: added, removedIDs: removed, modified: modified, unchangedCount: unchanged)
    }

    /// Construit l'instantané de la photothèque (empreintes + cache des tailles).
    private func makeSnapshot(items: [MediaItem], sizes: [String: String]?) -> LibraryStateSnapshot {
        var prints: [String: String] = [:]
        prints.reserveCapacity(items.count)
        var photos = 0
        var videos = 0
        var bytes: Int64 = 0
        for item in items {
            prints[item.id] = item.analysisFingerprint
            if item.isVideo {
                videos += 1
            } else {
                photos += 1
            }
            bytes += item.fileSize
        }
        var cache: [String: String]? = nil
        if let sizes = sizes {
            var filtered: [String: String] = [:]
            filtered.reserveCapacity(items.count)
            for item in items {
                if let entry = sizes[item.id] { filtered[item.id] = entry }
            }
            cache = filtered
        }
        return LibraryStateSnapshot(savedAt: Date(), photoCount: photos, videoCount: videos,
                                    totalBytes: bytes, fingerprints: prints, sizeCache: cache)
    }

    /// Enregistre l'état en arrière-plan (écriture atomique). `sizes` remplace le
    /// cache des tailles ; s'il est nil, le cache précédent est conservé.
    /// L'instantané est construit ET mis en file sur la même file sérialisée :
    /// le thread principal n'est jamais bloqué et deux sauvegardes ne peuvent pas
    /// se terminer dans le désordre.
    func save(items: [MediaItem], sizes: [String: String]? = nil, completion: (() -> Void)? = nil) {
        ioQueue.async { [weak self] in
            guard let self = self else { return }
            self.lock.lock()
            let previousSizes = self.snapshot?.sizeCache
            self.lock.unlock()
            let newSnapshot = self.makeSnapshot(items: items, sizes: sizes ?? previousSizes)
            self.lock.lock()
            self.snapshot = newSnapshot
            self.loaded = true
            self.lock.unlock()
            Self.write(newSnapshot)
            if let completion = completion {
                DispatchQueue.main.async { completion() }
            }
        }
    }

    /// Enregistre l'état et attend la fin de l'écriture (à appeler hors thread principal).
    func saveNow(items: [MediaItem], sizes: [String: String]? = nil) {
        ioQueue.sync {
            lock.lock()
            let previousSizes = snapshot?.sizeCache
            lock.unlock()
            let newSnapshot = makeSnapshot(items: items, sizes: sizes ?? previousSizes)
            lock.lock()
            snapshot = newSnapshot
            loaded = true
            lock.unlock()
            Self.write(newSnapshot)
        }
    }

    private static func write(_ value: LibraryStateSnapshot) {
        guard let directory = directoryURL, let url = fileURL else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            // Disque plein ou dossier indisponible : l'état sera simplement reconstruit.
        }
    }

    /// Supprime l'état enregistré (réinitialisation).
    /// Passe par la file d'écriture pour qu'une sauvegarde en attente ne recrée
    /// pas le fichier après sa suppression.
    func clear() {
        ioQueue.sync {
            lock.lock()
            snapshot = nil
            loaded = true
            lock.unlock()
            if let url = Self.fileURL {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }
}
