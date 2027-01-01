//
//  PhotoLibraryService.swift
//  Purio
//
//  Accès à la photothèque (Photos) : autorisation, chargement des photos et
//  vidéos avec leur poids, vignettes, suppression avec confirmation iOS.
//

import Photos
import UIKit

final class PhotoLibraryService {

    static let shared = PhotoLibraryService()
    private init() {}

    static func isAuthorizedOrLimited(_ status: PHAuthorizationStatus) -> Bool {
        status == .authorized || status == .limited
    }

    // MARK: - État

    private(set) var items: [MediaItem] = []
    private(set) var isLoaded = false
    private(set) var isLoading = false
    /// Date du dernier chargement complet (pour éviter un second balayage au lancement).
    private(set) var lastLoadedAt: Date?
    /// Cache des tailles par identifiant (identifiant → « modification|taille »).
    private(set) var assetSizeCache: [String: String] = [:]
    /// Progression réelle du chargement de la photothèque (0 à 1), sur le thread principal.
    var loadingProgressHandler: ((Double) -> Void)?

    /// La photothèque vient-elle d'être chargée (moins de `seconds` secondes) ?
    func wasLoadedRecently(within seconds: TimeInterval) -> Bool {
        guard isLoaded, let last = lastLoadedAt else { return false }
        return Date().timeIntervalSince(last) < seconds
    }

    private var assetsByID: [String: PHAsset] = [:]
    private var itemsByID: [String: MediaItem] = [:]
    private var pendingCompletions: [() -> Void] = []

    private let imageManager = PHCachingImageManager()
    private let queue = DispatchQueue(label: "com.anonymousdev-1.purio.library", qos: .userInitiated)

    var status: PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    var hasFullAccess: Bool { status == .authorized }
    var hasAnyAccess: Bool { Self.isAuthorizedOrLimited(status) }

    // MARK: - Autorisation

    func requestAccess(_ completion: @escaping (PHAuthorizationStatus) -> Void) {
        let current = status
        if current == .notDetermined {
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { newStatus in
                DispatchQueue.main.async { completion(newStatus) }
            }
        } else {
            DispatchQueue.main.async { completion(current) }
        }
    }

    // MARK: - Chargement

    /// Recharge la photothèque en arrière-plan (photos + vidéos, plus récentes d'abord).
    func refresh(completion: (() -> Void)? = nil) {
        if let completion = completion { pendingCompletions.append(completion) }

        guard hasAnyAccess else {
            items = []
            assetsByID = [:]
            itemsByID = [:]
            assetSizeCache = [:]
            isLoaded = true
            lastLoadedAt = Date()
            DispatchQueue.main.async { [weak self] in
                NotificationCenter.default.post(name: .libraryDidChange, object: nil)
                self?.finishRefresh()
            }
            return
        }

        if isLoading { return }
        isLoading = true

        queue.async { [weak self] in
            guard let self = self else { return }
            let options = PHFetchOptions()
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            let result = PHAsset.fetchAssets(with: options)

            var assets: [PHAsset] = []
            result.enumerateObjects { asset, _, _ in
                if asset.mediaType == .image || asset.mediaType == .video {
                    assets.append(asset)
                }
            }

            var newItems: [MediaItem] = []
            newItems.reserveCapacity(assets.count)
            var assetMap: [String: PHAsset] = [:]
            assetMap.reserveCapacity(assets.count)
            var newItemsByID: [String: MediaItem] = [:]
            newItemsByID.reserveCapacity(assets.count)
            let cachedSizes = LibraryStateStore.shared.cachedSizeEntries
            var newSizeCache: [String: String] = [:]
            newSizeCache.reserveCapacity(assets.count)
            let selector = PhotoLibraryService.fileSizeSelector
            let totalAssets = max(assets.count, 1)
            DispatchQueue.main.async { self.loadingProgressHandler?(0) }

            for (assetIndex, asset) in assets.enumerated() {
                if assetIndex % 120 == 119 || assetIndex == assets.count - 1 {
                    let value = Double(assetIndex + 1) / Double(totalAssets)
                    DispatchQueue.main.async { self.loadingProgressHandler?(value) }
                }
                let id = asset.localIdentifier
                assetMap[id] = asset
                let subtypes = asset.mediaSubtypes
                let isVideo = asset.mediaType == .video

                // Date de modification : si elle n'a pas changé depuis le dernier
                // lancement, la taille enregistrée est réutilisée sans relire les
                // ressources Photos (gain important sur les grandes photothèques).
                let modifiedStamp = Int((asset.modificationDate?.timeIntervalSince1970 ?? 0).rounded())
                var size: Int64 = 0
                var sizeIsEstimated = false
                var reused = false
                if modifiedStamp != 0, let cached = cachedSizes[id] {
                    let parts = cached.split(separator: "|", maxSplits: 2)
                    if parts.count == 3,
                       let cachedStamp = Int(parts[0]),
                       cachedStamp == modifiedStamp,
                       let cachedSize = Int64(parts[1]),
                       cachedSize > 0 {
                        size = cachedSize
                        sizeIsEstimated = parts[2] == "1"
                        reused = true
                    }
                }
                if !reused {
                    for resource in PHAssetResource.assetResources(for: asset) {
                        if let value = PhotoLibraryService.fileSize(of: resource, selector: selector) {
                            size += value
                        }
                    }
                    if size <= 0 {
                        if isVideo {
                            size = Int64(max(asset.duration, 1.0) * 900_000)
                        } else {
                            size = Int64(Double(asset.pixelWidth * asset.pixelHeight) * 0.4)
                        }
                        sizeIsEstimated = true
                    }
                }
                if modifiedStamp != 0 {
                    newSizeCache[id] = "\(modifiedStamp)|\(size)|\(sizeIsEstimated ? 1 : 0)"
                }

                let item = MediaItem(id: id,
                                     isVideo: isVideo,
                                     isLivePhoto: subtypes.contains(.photoLive),
                                     isScreenshot: subtypes.contains(.photoScreenshot),
                                     creationDate: asset.creationDate,
                                     duration: asset.duration,
                                     pixelWidth: asset.pixelWidth,
                                     pixelHeight: asset.pixelHeight,
                                     fileSize: size,
                                     sizeIsEstimated: sizeIsEstimated)
                newItems.append(item)
                newItemsByID[id] = item
            }

            DispatchQueue.main.async {
                self.items = newItems
                self.assetsByID = assetMap
                self.itemsByID = newItemsByID
                self.assetSizeCache = newSizeCache
                self.isLoaded = true
                self.isLoading = false
                self.lastLoadedAt = Date()
                self.pruneStoreIfNeeded()
                NotificationCenter.default.post(name: .libraryDidChange, object: nil)
                self.finishRefresh()
            }
        }
    }

    private func finishRefresh() {
        let completions = pendingCompletions
        pendingCompletions.removeAll()
        completions.forEach { $0() }
    }

    private func pruneStoreIfNeeded() {
        // Avec un accès complet uniquement : en accès limité, les photos non autorisées
        // n'apparaissent pas dans la liste mais restent dans les listes de l'app.
        guard hasFullAccess else { return }
        let existing = Set(items.map { $0.id })
        LibraryStore.shared.prune(existingIDs: existing)
    }

    private static let fileSizeSelector = NSSelectorFromString("fileSize")

    private static func fileSize(of resource: PHAssetResource, selector: Selector) -> Int64? {
        guard resource.responds(to: selector) else { return nil }
        if let number = resource.value(forKey: "fileSize") as? NSNumber {
            return number.int64Value
        }
        return nil
    }

    // MARK: - Accès aux éléments

    func asset(for id: String) -> PHAsset? {
        assetsByID[id]
    }

    func item(for id: String) -> MediaItem? {
        itemsByID[id]
    }

    func items(for ids: Set<String>) -> [MediaItem] {
        items.filter { ids.contains($0.id) }
    }

    // MARK: - Vignettes

    func cancelImageRequest(_ requestID: PHImageRequestID) {
        imageManager.cancelImageRequest(requestID)
    }

    /// Vignette rapide (grilles, cartes). Le complément est appelé sur le thread principal.
    @discardableResult
    func requestImage(for id: String, targetSize: CGSize,
                      completion: @escaping (UIImage?, Bool) -> Void) -> PHImageRequestID? {
        guard let asset = assetsByID[id] else {
            completion(nil, true)
            return nil
        }
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        return imageManager.requestImage(for: asset, targetSize: targetSize, contentMode: .aspectFill, options: options) { image, info in
            if let cancelled = info?[PHImageCancelledKey] as? Bool, cancelled { return }
            if info?[PHImageErrorKey] is Error { return }
            let degraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
            DispatchQueue.main.async { completion(image, !degraded) }
        }
    }

    /// Image en haute qualité (plein écran / balayage). Le complément est appelé sur le thread principal.
    @discardableResult
    func requestFullImage(for id: String, targetSize: CGSize,
                          progress: ((Double) -> Void)? = nil,
                          completion: @escaping (UIImage?) -> Void) -> PHImageRequestID? {
        guard let asset = assetsByID[id] else {
            completion(nil)
            return nil
        }
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.progressHandler = { value, _, _, _ in
            if let progress = progress {
                DispatchQueue.main.async { progress(value) }
            }
        }
        return imageManager.requestImage(for: asset, targetSize: targetSize, contentMode: .aspectFit, options: options) { image, info in
            if let cancelled = info?[PHImageCancelledKey] as? Bool, cancelled { return }
            if info?[PHImageErrorKey] is Error { return }
            if let degraded = info?[PHImageResultIsDegradedKey] as? Bool, degraded { return }
            DispatchQueue.main.async { completion(image) }
        }
    }

    // MARK: - Suppression

    /// Supprime des éléments de la photothèque. iOS demande toujours sa propre confirmation.
    /// Le complément est appelé sur le thread principal : (succès, octets libérés, nombre supprimé).
    func delete(ids: [String], completion: @escaping (Bool, Int64, Int) -> Void) {
        let unique = Array(Set(ids))
        guard !unique.isEmpty else {
            DispatchQueue.main.async { completion(true, 0, 0) }
            return
        }
        let assets = unique.compactMap { assetsByID[$0] }
        let freed = unique.compactMap { itemsByID[$0]?.fileSize }.reduce(0, +)

        if assets.isEmpty {
            // Déjà supprimés (ou introuvables) : on nettoie les listes.
            let gone = Set(unique)
            items.removeAll { gone.contains($0.id) }
            for id in unique {
                assetsByID.removeValue(forKey: id)
                itemsByID.removeValue(forKey: id)
            }
            LibraryStore.shared.removeDeleted(ids: gone)
            // Enregistre immédiatement l'état de la photothèque pour le prochain démarrage.
            LibraryStateStore.shared.save(items: items)
            DispatchQueue.main.async { completion(true, 0, 0) }
            return
        }

        PHPhotoLibrary.shared().performChanges({
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        }) { success, _ in
            DispatchQueue.main.async {
                if success {
                    let deleted = Set(unique)
                    self.items.removeAll { deleted.contains($0.id) }
                    for id in unique {
                        self.assetsByID.removeValue(forKey: id)
                        self.itemsByID.removeValue(forKey: id)
                    }
                    LibraryStore.shared.removeDeleted(ids: deleted)
                    // Enregistre l'état après la suppression réelle : le prochain démarrage
                    // n'aura qu'à comparer, sans rien réanalyser.
                    LibraryStateStore.shared.save(items: self.items)
                    NotificationCenter.default.post(name: .libraryDidChange, object: nil)
                    completion(true, freed, assets.count)
                } else {
                    completion(false, 0, 0)
                }
            }
        }
    }
}
