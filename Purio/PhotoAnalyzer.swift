//
//  PhotoAnalyzer.swift
//  Purio
//
//  Détection sur l'iPhone : doublons exacts, photos similaires (empreinte
//  perceptuelle locale), photos floues, dates (même jour toutes années,
//  plage de jours toutes années) et liste des mois.
//

import UIKit
import Photos

enum PhotoAnalyzer {

    /// Groupe d'éléments (doublons / similaires). `preselectedIDs` = sélection suggérée
    /// (tous sauf la meilleure photo du groupe).
    struct Group {
        let items: [MediaItem]
        let preselectedIDs: Set<String>

        var totalBytes: Int64 { items.reduce(0) { $0 + $1.fileSize } }
    }

    struct MonthInfo: Equatable {
        let year: Int
        let month: Int
        let count: Int
        let bytes: Int64

        var key: Int { year * 100 + month }
    }

    // MARK: - Doublons exacts

    /// Doublons exacts par métadonnées fiables : même type, mêmes dimensions,
    /// même durée (au millième) et même poids RÉEL de fichier. Une taille
    /// estimée n'est jamais utilisée comme preuve.
    static func exactDuplicatesByMetadata(in items: [MediaItem]) -> [Group] {
        var buckets: [String: [MediaItem]] = [:]
        for item in items where item.fileSize > 0 && !item.sizeIsEstimated {
            let key = "\(item.isVideo ? "v" : "p")-\(item.pixelWidth)x\(item.pixelHeight)-\(exactDurationKey(item))-\(item.fileSize)"
            buckets[key, default: []].append(item)
        }
        var groups: [Group] = []
        for (_, list) in buckets where list.count > 1 {
            groups.append(makeExactGroup(list))
        }
        return groups.sorted { $0.totalBytes > $1.totalBytes }
    }

    /// Doublons exacts de photos dont le poids est estimé : seules les photos
    /// réellement identiques (même vignette 64 px, mêmes dimensions et durée)
    /// sont regroupées. Aucune photo sans empreinte de contenu n'est groupée.
    static func exactDuplicatesByContent(in items: [MediaItem], contents: [String: String]) -> [Group] {
        var buckets: [String: [MediaItem]] = [:]
        for item in items where item.isPhoto && item.fileSize > 0 && item.sizeIsEstimated {
            let key = "p-\(item.pixelWidth)x\(item.pixelHeight)-\(exactDurationKey(item))"
            buckets[key, default: []].append(item)
        }
        var groups: [Group] = []
        for (_, list) in buckets where list.count > 1 {
            var byContent: [String: [MediaItem]] = [:]
            for item in list {
                guard let content = contents[item.id], !content.isEmpty else { continue }
                byContent[content, default: []].append(item)
            }
            for (_, same) in byContent where same.count > 1 {
                groups.append(makeExactGroup(same))
            }
        }
        return groups.sorted { $0.totalBytes > $1.totalBytes }
    }

    private static func exactDurationKey(_ item: MediaItem) -> Int {
        Int((item.duration * 1000).rounded())
    }

    private static func makeExactGroup(_ list: [MediaItem]) -> Group {
        let sorted = list.sorted { $0.sortDate < $1.sortDate }
        return Group(items: sorted, preselectedIDs: Set(sorted.dropFirst().map { $0.id }))
    }

    // MARK: - Photos similaires

    /// Photos proches (même journée, empreinte perceptuelle à distance ≤ 8 bits).
    static func similar(in items: [MediaItem],
                        progress: @escaping (Double) -> Void = { _ in },
                        isCancelled: @escaping () -> Bool = { false }) -> [Group] {
        let photos = items.filter { !$0.isVideo && !$0.isScreenshot }
        guard photos.count > 1 else { return [] }

        var hashes = [UInt64?](repeating: nil, count: photos.count)
        var dayKeys = [Int?](repeating: nil, count: photos.count)

        for (index, item) in photos.enumerated() {
            if isCancelled() { return [] }
            hashes[index] = dHash(for: item.id)
            if let date = item.creationDate {
                let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
                if let y = comps.year, let m = comps.month, let d = comps.day {
                    dayKeys[index] = y * 10000 + m * 100 + d
                }
            }
            if index % 15 == 0 || index == photos.count - 1 {
                progress(Double(index + 1) / Double(photos.count))
            }
        }

        // Union-find sur les indices de photos.
        var parent = Array(0..<photos.count)
        func find(_ x: Int) -> Int {
            var root = x
            while parent[root] != root {
                parent[root] = parent[parent[root]]
                root = parent[root]
            }
            return root
        }
        func union(_ a: Int, _ b: Int) {
            let ra = find(a)
            let rb = find(b)
            if ra != rb { parent[rb] = ra }
        }

        var byDay: [Int: [Int]] = [:]
        for index in photos.indices where hashes[index] != nil {
            if let key = dayKeys[index] {
                byDay[key, default: []].append(index)
            }
        }

        for (_, indices) in byDay where indices.count > 1 {
            for a in 0..<indices.count {
                if isCancelled() { return [] }
                guard let ha = hashes[indices[a]] else { continue }
                if a + 1 >= indices.count { continue }
                for b in (a + 1)..<indices.count {
                    guard let hb = hashes[indices[b]] else { continue }
                    if (ha ^ hb).nonzeroBitCount <= 8 {
                        union(indices[a], indices[b])
                    }
                }
            }
        }

        var clusters: [Int: [MediaItem]] = [:]
        for index in photos.indices where hashes[index] != nil {
            clusters[find(index), default: []].append(photos[index])
        }

        var groups: [Group] = []
        for (_, list) in clusters where list.count > 1 {
            let sorted = list.sorted { lhs, rhs in
                if lhs.pixels != rhs.pixels { return lhs.pixels > rhs.pixels }
                return lhs.fileSize > rhs.fileSize
            }
            groups.append(Group(items: sorted, preselectedIDs: Set(sorted.dropFirst().map { $0.id })))
        }
        return groups.sorted { $0.totalBytes > $1.totalBytes }
    }

    // MARK: - Photos floues

    /// Score de netteté (variance du laplacien sur une vignette 64 px).
    /// Seuil heuristique : en dessous de 120, la photo est proposée comme floue.
    static func blurry(in items: [MediaItem],
                       progress: @escaping (Double) -> Void = { _ in },
                       isCancelled: @escaping () -> Bool = { false }) -> [MediaItem] {
        let photos = items.filter { !$0.isVideo && !$0.isScreenshot && $0.pixelWidth >= 200 && $0.pixelHeight >= 200 }
        guard !photos.isEmpty else { return [] }
        var result: [MediaItem] = []
        for (index, item) in photos.enumerated() {
            if isCancelled() { return [] }
            if let score = sharpnessScore(for: item.id), score < 120 {
                result.append(item)
            }
            if index % 12 == 0 || index == photos.count - 1 {
                progress(Double(index + 1) / Double(photos.count))
            }
        }
        return result.sorted { $0.fileSize > $1.fileSize }
    }

    // MARK: - Analyse incrémentale (cache persistant)

    /// Mesures d'une photo calculées en une seule vignette.
    struct PhotoMetrics {
        let sharpness: Double?
        let dHash: UInt64?
        let content: String?
    }

    /// Calcule netteté + empreinte perceptuelle + empreinte de contenu à partir
    /// d'une même vignette 64 px.
    static func metrics(for id: String) -> PhotoMetrics {
        guard let image = requestThumbnail(for: id, size: CGSize(width: 64, height: 64)),
              let cgImage = image.cgImage else {
            return PhotoMetrics(sharpness: nil, dHash: nil, content: nil)
        }
        let pixels = grayscalePixels(of: cgImage, width: 64, height: 64)
        let sharp = pixels.flatMap { sharpness(ofPixels: $0, width: 64, height: 64) }
        let content = pixels.flatMap { contentFingerprint(ofPixels: $0) }
        return PhotoMetrics(sharpness: sharp, dHash: differenceHash(of: cgImage), content: content)
    }

    /// Photos floues reconstruites à partir des scores de netteté déjà connus.
    static func blurryItems(from items: [MediaItem], scores: [String: Double]) -> [MediaItem] {
        let photos = items.filter { !$0.isVideo && !$0.isScreenshot && $0.pixelWidth >= 200 && $0.pixelHeight >= 200 }
        var result: [MediaItem] = []
        for item in photos {
            if let score = scores[item.id], score < 120 {
                result.append(item)
            }
        }
        return result.sorted { $0.fileSize > $1.fileSize }
    }

    /// Groupes de photos similaires reconstruits à partir des empreintes déjà connues.
    static func similarGroups(from items: [MediaItem], hashes: [String: UInt64]) -> [Group] {
        let photos = items.filter { !$0.isVideo && !$0.isScreenshot }
        guard photos.count > 1 else { return [] }

        var itemHashes = [UInt64?](repeating: nil, count: photos.count)
        var dayKeys = [Int?](repeating: nil, count: photos.count)
        for (index, item) in photos.enumerated() {
            itemHashes[index] = hashes[item.id]
            if let date = item.creationDate {
                let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
                if let y = comps.year, let m = comps.month, let d = comps.day {
                    dayKeys[index] = y * 10000 + m * 100 + d
                }
            }
        }

        var parent = Array(0..<photos.count)
        func find(_ x: Int) -> Int {
            var root = x
            while parent[root] != root {
                root = parent[parent[root]]
            }
            return root
        }
        func union(_ a: Int, _ b: Int) {
            let ra = find(a)
            let rb = find(b)
            if ra != rb { parent[rb] = ra }
        }

        var byDay: [Int: [Int]] = [:]
        for index in photos.indices where itemHashes[index] != nil {
            if let key = dayKeys[index] {
                byDay[key, default: []].append(index)
            }
        }
        for (_, indices) in byDay where indices.count > 1 {
            for a in 0..<indices.count {
                guard let ha = itemHashes[indices[a]], a + 1 < indices.count else { continue }
                for b in (a + 1)..<indices.count {
                    guard let hb = itemHashes[indices[b]] else { continue }
                    if (ha ^ hb).nonzeroBitCount <= 8 {
                        union(indices[a], indices[b])
                    }
                }
            }
        }

        var clusters: [Int: [MediaItem]] = [:]
        for index in photos.indices where itemHashes[index] != nil {
            clusters[find(index), default: []].append(photos[index])
        }
        var groups: [Group] = []
        for (_, list) in clusters where list.count > 1 {
            let sorted = list.sorted { lhs, rhs in
                if lhs.pixels != rhs.pixels { return lhs.pixels > rhs.pixels }
                return lhs.fileSize > rhs.fileSize
            }
            groups.append(Group(items: sorted, preselectedIDs: Set(sorted.dropFirst().map { $0.id })))
        }
        return groups.sorted { $0.totalBytes > $1.totalBytes }
    }

    // MARK: - Dates

    static func dayMatches(_ dayMonth: DayMonth, in items: [MediaItem]) -> [MediaItem] {
        items.filter { item in
            guard let date = item.creationDate else { return false }
            return dayMonth.matches(date)
        }
    }

    static func rangeMatches(start: DayMonth, end: DayMonth, in items: [MediaItem]) -> [MediaItem] {
        items.filter { item in
            guard let date = item.creationDate else { return false }
            return DayMonth.isBetween(date, start: start, end: end)
        }
    }

    static func months(in items: [MediaItem]) -> [MonthInfo] {
        var buckets: [Int: (count: Int, bytes: Int64)] = [:]
        for item in items {
            guard let date = item.creationDate else { continue }
            let comps = Calendar.current.dateComponents([.year, .month], from: date)
            guard let y = comps.year, let m = comps.month else { continue }
            let key = y * 100 + m
            var current = buckets[key] ?? (count: 0, bytes: 0)
            current.count += 1
            current.bytes += item.fileSize
            buckets[key] = current
        }
        return buckets.compactMap { key, value in
            MonthInfo(year: key / 100, month: key % 100, count: value.count, bytes: value.bytes)
        }.sorted { lhs, rhs in
            if lhs.year != rhs.year { return lhs.year > rhs.year }
            return lhs.month > rhs.month
        }
    }

    // MARK: - Analyse d'image (locale, sans réseau)

    private static func requestThumbnail(for id: String, size: CGSize) -> UIImage? {
        guard let asset = PhotoLibraryService.shared.asset(for: id) else { return nil }
        let options = PHImageRequestOptions()
        options.isSynchronous = true
        options.isNetworkAccessAllowed = false
        options.deliveryMode = .fastFormat
        options.resizeMode = .fast
        var result: UIImage?
        PHImageManager.default().requestImage(for: asset, targetSize: size, contentMode: .aspectFill, options: options) { image, _ in
            result = image
        }
        return result
    }

    private static func dHash(for id: String) -> UInt64? {
        guard let image = requestThumbnail(for: id, size: CGSize(width: 40, height: 40)),
              let cgImage = image.cgImage else { return nil }
        return differenceHash(of: cgImage)
    }

    private static func sharpnessScore(for id: String) -> Double? {
        guard let image = requestThumbnail(for: id, size: CGSize(width: 64, height: 64)),
              let cgImage = image.cgImage else { return nil }
        return sharpness(of: cgImage)
    }

    /// Dessine l'image en niveaux de gris dans un tampon de `width` × `height` octets.
    private static func grayscalePixels(of cgImage: CGImage, width: Int, height: Int) -> [UInt8]? {
        var pixels = [UInt8](repeating: 0, count: width * height)
        let drawn: Bool = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let base = raw.baseAddress,
                  let context = CGContext(data: base, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? pixels : nil
    }

    /// Empreinte perceptuelle (dHash 64 bits) calculée sur une image déjà chargée.
    private static func differenceHash(of cgImage: CGImage) -> UInt64? {
        let width = 9
        let height = 8
        guard let pixels = grayscalePixels(of: cgImage, width: width, height: height) else { return nil }
        var hash: UInt64 = 0
        var bit: UInt64 = 0
        for y in 0..<height {
            for x in 0..<(width - 1) {
                let left = pixels[y * width + x]
                let right = pixels[y * width + x + 1]
                if left > right { hash |= (UInt64(1) << bit) }
                bit += 1
            }
        }
        return hash
    }

    /// Score de netteté (variance du laplacien sur 64 px) calculé sur une image déjà chargée.
    private static func sharpness(of cgImage: CGImage) -> Double? {
        guard let pixels = grayscalePixels(of: cgImage, width: 64, height: 64) else { return nil }
        return sharpness(ofPixels: pixels, width: 64, height: 64)
    }

    /// Variance du laplacien sur un tampon de pixels en niveaux de gris.
    private static func sharpness(ofPixels pixels: [UInt8], width: Int, height: Int) -> Double? {
        guard width > 2, height > 2, pixels.count >= width * height else { return nil }
        var sum = 0.0
        var count = 0
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) {
                let index = y * width + x
                let center = Double(pixels[index])
                let up = Double(pixels[index - width])
                let down = Double(pixels[index + width])
                let left = Double(pixels[index - 1])
                let right = Double(pixels[index + 1])
                let laplacian = 4.0 * center - up - down - left - right
                sum += laplacian * laplacian
                count += 1
            }
        }
        guard count > 0 else { return nil }
        return sum / Double(count)
    }

    /// Empreinte de contenu 128 bits (deux FNV-1a) des pixels 64 × 64.
    /// Deux exemplaires d'une même photo donnent la même empreinte ; deux
    /// photos différentes, même très proches, donnent des empreintes différentes.
    private static func contentFingerprint(ofPixels pixels: [UInt8]) -> String? {
        guard !pixels.isEmpty else { return nil }
        var h1: UInt64 = 14695981039346656037
        var h2: UInt64 = 1099511628211 ^ 0x9e3779b97f4a7c15
        for value in pixels {
            let v = UInt64(value)
            h1 ^= v
            h1 = h1 &* 1099511628211
            h2 ^= v &+ 0x9e
            h2 = h2 &* 0x100000001b3 &+ 0x517cc1b727220a95
        }
        return String(h1, radix: 16) + ":" + String(h2, radix: 16)
    }
}
