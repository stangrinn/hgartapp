import CryptoKit
import Foundation

enum ARVideoCache {
    private enum CacheError: LocalizedError {
        case invalidSourceURL
        case invalidResponse
        case downloadFailed(statusCode: Int)
        case emptyDownload
        case cacheDirectoryUnavailable
        case cacheFileUnavailable

        var errorDescription: String? {
            switch self {
            case .invalidSourceURL:
                return "The video URL must use HTTPS."
            case .invalidResponse:
                return "The video download returned an invalid response."
            case .downloadFailed(let statusCode):
                return "The video download returned HTTP status \(statusCode)."
            case .emptyDownload:
                return "The downloaded video file is empty."
            case .cacheDirectoryUnavailable:
                return "The video cache directory is unavailable."
            case .cacheFileUnavailable:
                return "The downloaded video is unavailable."
            }
        }
    }

    static func cachedURL(for remoteURL: URL, revision: String?) -> URL? {
        guard let fileURL = fileURL(for: remoteURL, revision: revision),
              FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }

        return fileURL
    }

    static func localURL(for remoteURL: URL, revision: String?) async throws -> URL {
        if let cached = cachedURL(for: remoteURL, revision: revision) { return cached }
        do {
            try await download(remoteURL, revision: revision)
        } catch {
            if let cached = cachedURL(for: remoteURL, revision: revision) { return cached }
            throw error
        }
        guard let cached = cachedURL(for: remoteURL, revision: revision) else {
            throw CacheError.cacheFileUnavailable
        }
        return cached
    }

    static func download(_ remoteURL: URL, revision: String?) async throws {
        guard remoteURL.scheme == "https", remoteURL.host != nil else {
            throw CacheError.invalidSourceURL
        }
        guard let destination = fileURL(for: remoteURL, revision: revision) else {
            throw CacheError.cacheDirectoryUnavailable
        }

        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: destination.path) {
            return
        }

        let (temporaryURL, response) = try await URLSession.shared.download(from: remoteURL)
        guard let response = response as? HTTPURLResponse else {
            throw CacheError.invalidResponse
        }
        guard (200..<300).contains(response.statusCode) else {
            throw CacheError.downloadFailed(statusCode: response.statusCode)
        }

        let attributes = try fileManager.attributesOfItem(atPath: temporaryURL.path)
        guard let fileSize = attributes[.size] as? NSNumber, fileSize.intValue > 0 else {
            throw CacheError.emptyDownload
        }

        try fileManager.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true,
            attributes: nil
        )

        if !fileManager.fileExists(atPath: destination.path) {
            try fileManager.moveItem(at: temporaryURL, to: destination)
        }
    }

    private static func fileURL(for remoteURL: URL, revision: String?) -> URL? {
        guard let cachesDirectory = FileManager.default.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first else {
            return nil
        }

        var cacheKey = Data(remoteURL.absoluteString.utf8)
        cacheKey.append(0)
        cacheKey.append(contentsOf: (revision ?? "").utf8)
        let digest = SHA256.hash(data: cacheKey)
            .map { String(format: "%02x", Int($0)) }
            .joined()

        return cachesDirectory
            .appendingPathComponent("ARVideos", isDirectory: true)
            .appendingPathComponent("\(digest).mp4")
    }
}
