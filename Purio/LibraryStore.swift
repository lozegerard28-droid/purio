//
//  LibraryStore.swift
//  Purio
//
//  Deux listes persistantes : les éléments gardés (exclus des autres listes)
//  et la liste « à supprimer » (icône flottante). Tout est stocké sur l'iPhone.
//

import Foundation

final class LibraryStore {

    static let shared = LibraryStore()

    private let keptKey = "purio.keptIDs"
    private let pendingKey = "purio.pendingDeleteIDs"
    private let defaults = UserDefaults.standard

    private(set) var keptIDs: Set<String>
    private(set) var pendingDeleteIDs: Set<String>

    private init() {
        keptIDs = Set(defaults.stringArray(forKey: keptKey) ?? [])
        pendingDeleteIDs = Set(defaults.stringArray(forKey: pendingKey) ?? [])
    }

    // MARK: - Lecture

    var keptCount: Int { keptIDs.count }
    var pendingCount: Int { pendingDeleteIDs.count }

    func isExcluded(_ id: String) -> Bool {
        keptIDs.contains(id) || pendingDeleteIDs.contains(id)
    }

    // MARK: - Écriture

    func markKept(_ id: String) {
        keptIDs.insert(id)
        pendingDeleteIDs.remove(id)
        save()
    }

    func markPendingDelete(_ id: String) {
        pendingDeleteIDs.insert(id)
        keptIDs.remove(id)
        save()
    }

    /// Ajout groupé à la liste « À supprimer » (une seule notification).
    func markPendingDelete(ids: [String]) {
        guard !ids.isEmpty else { return }
        for id in ids {
            pendingDeleteIDs.insert(id)
            keptIDs.remove(id)
        }
        save()
    }

    func removeFromKept(_ id: String) {
        if keptIDs.remove(id) != nil { save() }
    }

    func removeFromPending(_ id: String) {
        if pendingDeleteIDs.remove(id) != nil { save() }
    }

    func clearKept() {
        guard !keptIDs.isEmpty else { return }
        keptIDs.removeAll()
        save()
    }

    func clearPending() {
        guard !pendingDeleteIDs.isEmpty else { return }
        pendingDeleteIDs.removeAll()
        save()
    }

    func resetAll() {
        guard !keptIDs.isEmpty || !pendingDeleteIDs.isEmpty else { return }
        keptIDs.removeAll()
        pendingDeleteIDs.removeAll()
        save()
    }

    /// Retire des listes les identifiants absents de la photothèque.
    func prune(existingIDs: Set<String>) {
        let keptBefore = keptIDs.count
        let pendingBefore = pendingDeleteIDs.count
        keptIDs.formIntersection(existingIDs)
        pendingDeleteIDs.formIntersection(existingIDs)
        if keptIDs.count != keptBefore || pendingDeleteIDs.count != pendingBefore {
            save()
        }
    }

    /// Après une suppression réelle : retire les identifiants des deux listes.
    func removeDeleted(ids: Set<String>) {
        let keptBefore = keptIDs.count
        let pendingBefore = pendingDeleteIDs.count
        keptIDs.subtract(ids)
        pendingDeleteIDs.subtract(ids)
        if keptIDs.count != keptBefore || pendingDeleteIDs.count != pendingBefore {
            save()
        }
    }

    private func save() {
        defaults.set(Array(keptIDs), forKey: keptKey)
        defaults.set(Array(pendingDeleteIDs), forKey: pendingKey)
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .libraryStoreDidChange, object: nil)
        }
    }
}
