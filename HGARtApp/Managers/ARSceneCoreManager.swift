//
//  Untitled.swift
//  HGARt
//
//  Created by  Stanislav Grinshpun on 2025-04-13.
//

import Foundation
import ARKit
import CryptoKit
import UIKit
import SceneKit
import os

private struct CatalogVideosResponse: Decodable {
    struct Data: Decodable {
        struct Products: Decodable {
            struct Product: Decodable {
                struct Fields: Decodable {
                    struct Video: Decodable {
                        let source: String
                    }
                    let arId: String?
                    let assetVideoMobile: Video?
                    let assetVideoFull: Video?
                }
                let customFields: Fields?
            }
            let totalItems: Int
            let items: [Product]
        }
        let products: Products
    }
    let data: Data?
    let errors: [GraphQLError]?

    struct GraphQLError: Decodable {
        let message: String
    }
}

enum ARTargetsError: Error {
    case configMissing
    case configInvalid
    case noTargetsLoaded
}

private extension Bundle {
    var appBuild: String {
        object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
    }
}

class ARSceneCoreManager: NSObject {

    private static let remoteConfigURL: URL = AppSettings.websiteURL.appendingPathComponent("ar-config.json")
    private static let logger = Logger(subsystem: "art.hgart", category: "catalog-videos")

    private var targets: [ARTarget] = []
    private var referenceImages: Set<ARReferenceImage> = []
    private let referenceImagesQueue: DispatchQueue = DispatchQueue(label: "ARSceneCoreManager.referenceImages")
    private let decodeQueue: DispatchQueue = DispatchQueue(label: "ARSceneCoreManager.decode", qos: .userInitiated)
    // Full-size previews are ~18 MB decoded each; ARKit does not need that resolution.
    private static let maxReferencePixelSize: Int = 1024
    private let sceneView: ARSCNView
    private let urlSession: URLSession
    
    private let fileManager: FileManager = FileManager.default
    private lazy var cacheDirectory: URL = {
        let paths: [URL] = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)
        let cacheDir: URL = paths[0].appendingPathComponent("ARImages", isDirectory: true)
        try? fileManager.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        return cacheDir
    }()

    private lazy var cachedConfigURL: URL = {
        let paths: [URL] = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)
        return paths[0].appendingPathComponent("ar-config.json")
    }()
        
    // Keyed by the image URL: Vendure issues a new URL when an asset is replaced.
    private func cachedImagePath(for imageUrl: String) -> URL {
        let digest: String = SHA256.hash(data: Data(imageUrl.utf8)).map { String(format: "%02x", $0) }.joined()
        return cacheDirectory.appendingPathComponent("\(digest).img")
    }

    private func purgeStaleCache(keeping targets: [ARTarget]) {
        let keep: Set<String> = Set(targets.map { cachedImagePath(for: $0.imageUrl).lastPathComponent })
        let files: [String] = (try? fileManager.contentsOfDirectory(atPath: cacheDirectory.path)) ?? []

        for file: String in files where !keep.contains(file) {
            try? fileManager.removeItem(at: cacheDirectory.appendingPathComponent(file))
        }
    }
    
    init(sceneView: ARSCNView, urlSession: URLSession = .shared) {
        self.sceneView = sceneView
        self.urlSession = urlSession
    }

    private func addReferenceImage(_ cgImage: CGImage, for target: ARTarget) {
        let arImage = ARReferenceImage(cgImage, orientation: .up, physicalWidth: CGFloat(target.physicalWidth))
        arImage.name = target.id
        referenceImagesQueue.sync { _ = referenceImages.insert(arImage) }
    }

    private func downsampledImage(at url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: Self.maxReferencePixelSize
        ]

        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private func decodeTargets(from data: Data) -> [ARTarget]? {
        guard let decoded: ARTargetsConfig = try? JSONDecoder().decode(ARTargetsConfig.self, from: data) else {
            return nil
        }

        let enabledTargets = decoded.enabledTargets
        guard Set(enabledTargets.map(\.id)).count == enabledTargets.count else {
            return nil
        }

        return enabledTargets
    }

    private func bundleTargetsResult() -> Result<[ARTarget], ARTargetsError> {
        guard let bundleURL = Bundle.main.url(forResource: "ar-config", withExtension: "json") else {
            return .failure(.configMissing)
        }

        guard let bundleData = try? bundledConfigData(at: bundleURL),
              let bundleTargets = decodeTargets(from: bundleData) else {
            return .failure(.configInvalid)
        }

        return .success(bundleTargets)
    }

    /// The bundled config holds production URLs; debug builds read the same paths from the dev site.
    private func bundledConfigData(at url: URL) throws -> Data {
        #if DEBUG
        let config = try String(contentsOf: url, encoding: .utf8)
        return Data(config.replacingOccurrences(
            of: "\(AppSettings.productionURL.absoluteString)/",
            with: "\(AppSettings.websiteURL.absoluteString)/"
        ).utf8)
        #else
        return try Data(contentsOf: url)
        #endif
    }

    private func productURLsFromBundle(_ targets: [ARTarget]) -> [ARTarget] {
        guard case .success(let bundledTargets) = bundleTargetsResult() else {
            Self.logger.warning("Bundled artwork links unavailable")
            return targets
        }
        let urls = Dictionary(uniqueKeysWithValues: bundledTargets.compactMap { target in
            target.productUrl.map { (target.id, $0) }
        })
        return targets.map { target in
            var target = target
            if target.productUrl == nil { target.productUrl = urls[target.id] }
            return target
        }
    }

    func referenceImageURL(for target: ARTarget) -> URL? {
        let url = cachedImagePath(for: target.imageUrl)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    private func fetchTargetsConfig(completion: @escaping (Result<[ARTarget], ARTargetsError>) -> Void) {
        #if DEBUG
            // Always use the bundled config during development so local target edits take effect immediately.
            completion(bundleTargetsResult())
            return
        #endif

        let request: URLRequest = URLRequest(
            url: Self.remoteConfigURL,
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: 8
        )

        urlSession.dataTask(with: request) { [weak self] data, response, _ in
            guard let self: ARSceneCoreManager else { return }

            if let data,
               let httpResponse = response as? HTTPURLResponse,
               (200...299).contains(httpResponse.statusCode),
               let remoteTargets = self.decodeTargets(from: data),
               !remoteTargets.isEmpty {
                try? data.write(to: self.cachedConfigURL, options: .atomic)
                completion(.success(self.productURLsFromBundle(remoteTargets)))
                return
            }

            if let cachedData = try? Data(contentsOf: self.cachedConfigURL),
               let cachedTargets = self.decodeTargets(from: cachedData),
               !cachedTargets.isEmpty {
                completion(.success(self.productURLsFromBundle(cachedTargets)))
                return
            }

            completion(self.bundleTargetsResult())
        }.resume()
    }

    private func fetchCatalogVideos(
        targets: [ARTarget],
        skip: Int = 0,
        videos: [String: String] = [:],
        completion: @escaping ([String: String]) -> Void
    ) {
        let filters = targets.map { ["arId": ["eq": $0.id]] }
        let query = """
        query ARVideos($options: ProductListOptions) {
            products(options: $options) {
                totalItems
                items { customFields { arId assetVideoMobile { source } assetVideoFull { source } } }
            }
        }
        """
        let body: [String: Any] = [
            "query": query,
            "variables": ["options": ["filter": ["_or": filters], "take": 100, "skip": skip]]
        ]
        let encodedBody: Data
        do {
            encodedBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            Self.logger.error("Cannot encode catalog video request: \(error.localizedDescription)")
            completion([:])
            return
        }
        let url = Self.remoteConfigURL.deletingLastPathComponent().appendingPathComponent("shop-api", isDirectory: true)
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = encodedBody
        urlSession.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }
            guard error == nil, let data, let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode) else {
                Self.logger.warning("Catalog videos unavailable: \(error?.localizedDescription ?? "HTTP error")")
                completion([:])
                return
            }
            do {
                let result = try JSONDecoder().decode(CatalogVideosResponse.self, from: data)
                guard result.errors?.isEmpty != false, let products = result.data?.products else {
                    Self.logger.warning("Catalog video query failed: \(result.errors?.first?.message ?? "missing data")")
                    completion([:])
                    return
                }
                var updated = videos
                for product in products.items {
                    guard let fields = product.customFields, let id = fields.arId,
                          let source = fields.assetVideoMobile?.source ?? fields.assetVideoFull?.source else {
                        continue
                    }
                    guard let videoURL = URL(string: source), videoURL.scheme == "https", videoURL.host != nil else {
                        Self.logger.warning("Invalid catalog video URL for AR target \(id)")
                        continue
                    }
                    updated[id] = source
                }
                let nextSkip = skip + products.items.count
                if nextSkip < products.totalItems && products.items.isEmpty {
                    Self.logger.warning("Incomplete catalog video response")
                    completion([:])
                } else if nextSkip < products.totalItems {
                    self.fetchCatalogVideos(targets: targets, skip: nextSkip, videos: updated, completion: completion)
                } else {
                    completion(updated)
                }
            } catch {
                Self.logger.warning("Cannot decode catalog videos: \(error.localizedDescription)")
                completion([:])
            }
        }.resume()
    }

    /**
        Loads the targets from the remote config (with cache/bundle fallback) and prepares reference images.
        - progress: Called on the main queue with a value from 0.0 to 1.0 as reference images finish loading.
        - completion: Called on the main queue with the loaded targets, or an error when no target can be tracked.
    */
    func loadTargets(
        progress: ((Float) -> Void)? = nil,
        completion: @escaping (Result<[ARTarget], ARTargetsError>) -> Void
    ) {
        fetchTargetsConfig { [weak self] configResult in
            guard let self else { return }

            switch configResult {
            case .failure(let error):
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            case .success(let configuredTargets):
                guard !configuredTargets.isEmpty else {
                    DispatchQueue.main.async {
                        completion(.failure(.noTargetsLoaded))
                    }
                    return
                }
                self.fetchCatalogVideos(targets: configuredTargets) { [weak self] videos in
                    guard let self else { return }
                    let loadedTargets = configuredTargets.map { target in
                        var target = target
                        if let video = videos[target.id] {
                            target.videoUrl = video
                        }
                        return target
                    }
                    self.targets = loadedTargets
                    self.purgeStaleCache(keeping: loadedTargets)

                    let group = DispatchGroup()
                    self.referenceImagesQueue.sync { self.referenceImages.removeAll() }

                    let totalCount = loadedTargets.count
                    var completedCount = 0
                    let countLock = NSLock()

                    let reportProgress = {
                        countLock.lock()
                        completedCount += 1
                        let count = completedCount
                        countLock.unlock()

                        DispatchQueue.main.async {
                            let ratio = Float(count) / Float(totalCount)
                            progress?(ratio)
                        }
                    }

                    for target in loadedTargets {
                        guard let imageUrl = URL(string: target.imageUrl) else {
                            print("ARSessionManager: Invalid image URL for target: \(target.name)")
                            reportProgress()
                            continue
                        }

                        group.enter()

                        let cachedPath = self.cachedImagePath(for: target.imageUrl)

                        if self.fileManager.fileExists(atPath: cachedPath.path) {
                            self.decodeQueue.async {
                                autoreleasepool {
                                    if let cgImage = self.downsampledImage(at: cachedPath) {
                                        self.addReferenceImage(cgImage, for: target)
                                    }
                                }

                                reportProgress()
                                group.leave()
                            }
                            continue
                        }

                        #if DEBUG
                            let effectiveImageURL = self.urlByAddingBuster(imageUrl.absoluteString) ?? imageUrl
                        #else
                            let effectiveImageURL = imageUrl
                        #endif

                        let imageRequest = URLRequest(url: effectiveImageURL)

                        self.urlSession.downloadTask(with: imageRequest) { [weak self] tempURL, _, error in
                            guard let self else {
                                reportProgress()
                                group.leave()
                                return
                            }

                            if let error = error {
                                print("ARSessionManager: Failed to load image for target \(target.name): \(error.localizedDescription)")
                            }

                            // The temp file is removed when this handler returns, so move it before decoding.
                            var storedURL: URL?

                            if let tempURL {
                                try? self.fileManager.removeItem(at: cachedPath)
                                storedURL = (try? self.fileManager.moveItem(at: tempURL, to: cachedPath)) != nil ? cachedPath : nil
                            }

                            self.decodeQueue.async {
                                autoreleasepool {
                                    if let storedURL, let cgImage = self.downsampledImage(at: storedURL) {
                                        self.addReferenceImage(cgImage, for: target)
                                    } else {
                                        print("ARSessionManager: Failed to create image for target \(target.name)")
                                        try? self.fileManager.removeItem(at: cachedPath)
                                    }
                                }

                                reportProgress()
                                group.leave()
                            }
                        }.resume()
                    }

                    group.notify(queue: .main) {
                        let images = self.referenceImagesQueue.sync { self.referenceImages }

                        guard !images.isEmpty else {
                            completion(.failure(.noTargetsLoaded))
                            return
                        }

                        completion(.success(self.targets))
                    }
                }
            }
        }
    }

    func startARSession() {
        let images = referenceImagesQueue.sync { referenceImages }
        guard !images.isEmpty else { return }

        let configuration = ARImageTrackingConfiguration()
        configuration.trackingImages = images
        configuration.maximumNumberOfTrackedImages = images.count
        sceneView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    /**
        Loads the targets from the config file and starts the session.
        - completion: Called on the main queue with the loaded targets, or an error when no target can be tracked.
    */
    func loadTargetsAndStartARSession(
        progress: ((Float) -> Void)? = nil,
        completion: @escaping (Result<[ARTarget], ARTargetsError>) -> Void
    ) {
        loadTargets(progress: progress) { [weak self] result in
            if case .success = result {
                self?.startARSession()
            }
            completion(result)
        }
    }
    
    private func urlByAddingBuster(_ raw: String, key: String = "v") -> URL? {
        guard var comps = URLComponents(string: raw) else { return nil }
        var q = comps.queryItems ?? []
        // Use build number as a stable buster per build; fallback to timestamp during dev runs
        let value = Bundle.main.appBuild.isEmpty ? String(Int(Date().timeIntervalSince1970)) : Bundle.main.appBuild
        q.append(URLQueryItem(name: key, value: value))
        comps.queryItems = q
        return comps.url
    }
}
