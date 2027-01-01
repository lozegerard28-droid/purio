//
//  AnalysisCache.swift
//  Purio
//
//  Cache persistant des mesures d'analyse par photo (netteté + empreinte
//  perceptuelle). Au lancement suivant, Purio compare la photothèque à ce
//  cache et ne calcule que les photos nouvelles ou modifiées.
//

import Foundation

/// Mesures d'une photo, réutilisables d'un lancement à l'autre.
struct AnalysisMetric: Codable {
    /// Empreinte de l'élément (dimensions, poids, durée, date) : si elle change,
    /// la photo a été modifiée et doit être réanalysée.
    var fingerprint: String
    /// Score de netteté (variance du laplacien) ; nil si non calculable.
    var blur: Double?
    /// Empreinte perceptuelle (dHash 64 bits en hexadécimal) ; nil si non calculable.
    var dhash: String?
    /// true = analyse terminée pour cette empreinte (même si les deux mesures sont nil).
    var done: Bool
    /// Empreinte de contenu 128 bits de la vignette 64 px.
    var content: String?
    /// Miniature 16 × 16 en niveaux de gris (base64) : elle sert à comparer
    /// la ressemblance des images pour les doublons de photos.
    var thumb: String?
    /// Version du calcul (2 = miniature de ressemblance incluse) ; les mesures
    /// plus anciennes sont recalculées une fois.
    var version: Int?
}

extension MediaItem {
    /// Clé de comparaison rapide pour le cache d'analyse.
    var analysisFingerprint: String {
        let date = Int((creationDate?.timeIntervalSince1970 ?? 0).rounded())
        return "\(pixelWidth)x\(pixelHeight)|\(Int(fileSize))|\(Int(duration.rounded()))|\(date)"
    }
}

/// Stockage du cache dans Application Support/Purio/analysis-cache.json
/// (écrit sur une file dédiée pour ne jamais bloquer l'interface).
final class AnalysisCacheStore {

    static let shared = AnalysisCacheStore()

    private let ioQueue = DispatchQueue(label: "com.anonymousdev-1.purio.analysisCacheIO", qos: .utility)
    /// Protège les mesures en mémoire (analyse en arrière-plan, vidage depuis les Réglages)
    /// et l'ordre des écritures disque par rapport au vidage.
    private let lock = NSLock()
    private var metrics: [String: AnalysisMetric] = [:]
    private var loaded = false
    private var lastSavedCount = -1

    private init() {}

    private static var directoryURL: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return base.appendingPathComponent("Purio", isDirectory: true)
    }

    private static var fileURL: URL? {
        directoryURL?.appendingPathComponent("analysis-cache.json")
    }

    /// Charge le cache (une seule fois, lecture synchrone très rapide).
    /// À appeler depuis la file d'analyse.
    func load() -> [String: AnalysisMetric] {
        lock.lock()
        defer { lock.unlock() }
        if loaded { return metrics }
        loaded = true
        guard let url = Self.fileURL, let data = try? Data(contentsOf: url) else { return metrics }
        if let decoded = try? JSONDecoder().decode([String: AnalysisMetric].self, from: data) {
            metrics = decoded
        }
        return metrics
    }

    func metric(for id: String) -> AnalysisMetric? {
        lock.lock()
        defer { lock.unlock() }
        return metrics[id]
    }

    func set(_ metric: AnalysisMetric, for id: String) {
        lock.lock()
        defer { lock.unlock() }
        metrics[id] = metric
    }

    /// Remplace tout le contenu (après avoir retiré les éléments disparus).
    func replaceAll(_ newMetrics: [String: AnalysisMetric]) {
        lock.lock()
        defer { lock.unlock() }
        metrics = newMetrics
    }

    /// Retire du cache les photos disparues de la photothèque (identifiants absents
    /// ou supprimés explicitement). Retourne true si le cache a été modifié.
    @discardableResult
    func prune(existingIDs: Set<String>, removedIDs: Set<String> = []) -> Bool {
        let all = load()
        let kept = all.filter { existingIDs.contains($0.key) && !removedIDs.contains($0.key) }
        guard kept.count != all.count else { return false }
        replaceAll(kept)
        saveNow()
        return true
    }

    /// Enregistre le cache en arrière-plan (snapshot immuable).
    func save() {
        lock.lock()
        guard loaded else {
            lock.unlock()
            return
        }
        let snapshot = metrics
        lastSavedCount = snapshot.count
        // La mise en file est faite sous le verrou : une écriture ne peut pas se
        // glisser après un vidage (clear) et recréer le fichier supprimé.
        ioQueue.async {
            Self.write(snapshot)
        }
        lock.unlock()
    }

    /// Enregistre le cache et attend la fin de l'écriture (fin d'initialisation).
    func saveNow() {
        lock.lock()
        guard loaded else {
            lock.unlock()
            return
        }
        let snapshot = metrics
        lastSavedCount = snapshot.count
        ioQueue.sync {
            Self.write(snapshot)
        }
        lock.unlock()
    }

    private static func write(_ snapshot: [String: AnalysisMetric]) {
        guard let directory = directoryURL, let url = fileURL else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: url, options: .atomic)
        } catch {
            // Disque plein ou dossier indisponible : le cache sera simplement recalculé.
        }
    }

    /// Supprime le cache (réinitialisation des choix).
    /// Passe par la file d'écriture : les écritures déjà en attente se terminent
    /// avant la suppression du fichier, qui ne peut donc pas être recréé après coup.
    func clear() {
        lock.lock()
        loaded = true
        metrics = [:]
        lastSavedCount = -1
        ioQueue.sync {
            if let url = Self.fileURL {
                try? FileManager.default.removeItem(at: url)
            }
        }
        lock.unlock()
    }
}
