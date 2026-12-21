import Foundation
import CryptoKit

/// Only this installer talks to the network. It never receives a prompt.
actor GemmaFiles {
    static let revision = "15fed4eafb456c6fcb2a1165f19ac609670ed14b"
    static let repository = "https://huggingface.co/mlx-community/gemma-3-1b-it-qat-4bit"
    private static let weightsDigest = "b6010f6b03a83f973ca8708eb5784d5b0f80c0e7e9143dbb4c95d0eefe39c837"
    private static let weights = "model.safetensors"
    private static let files = [
        "config.json", "added_tokens.json", "special_tokens_map.json",
        "tokenizer_config.json", "tokenizer.json", "model.safetensors.index.json", weights
    ]

    static var directory: URL {
        URL.applicationSupportDirectory.appending(path: "Gemma-\(revision)", directoryHint: .isDirectory)
    }

    static var installed: Bool {
        let manager = FileManager.default
        return files.allSatisfy { manager.fileExists(atPath: directory.appending(path: $0).path) }
    }

    typealias Status = @Sendable (String) -> Void

    func install(report: @escaping Status) async throws {
        guard !Self.installed else { return }
        let manager = FileManager.default
        let root = URL.applicationSupportDirectory
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        var staging = root.appending(path: "Gemma-installing", directoryHint: .isDirectory)
        if manager.fileExists(atPath: staging.path) { try manager.removeItem(at: staging) }
        try manager.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: staging) }
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try staging.setResourceValues(flags)

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForResource = 3600
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }

        for file in Self.files {
            try Task.checkCancellation()
            guard let remote = URL(string: "\(Self.repository)/resolve/\(Self.revision)/\(file)") else {
                throw URLError(.badURL)
            }
            report(file == Self.weights ? "Downloading weights…" : "Downloading tokenizer and settings…")
            let reporter = DownloadMeter(report: report, isWeights: file == Self.weights)
            let (url, response) = try await session.download(for: URLRequest(url: remote), delegate: reporter)
            defer { try? manager.removeItem(at: url) }
            try Task.checkCancellation()
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw CoachError.unavailable("Couldn’t download \(file) from Hugging Face. Check your connection and retry.")
            }
            if file == Self.weights {
                report("Checking the model…")
                try verifyWeights(at: url)
            } else {
                let content = try Data(contentsOf: url, options: .mappedIfSafe)
                guard try JSONSerialization.jsonObject(with: content) is [String: Any] else {
                    throw CoachError.unavailable("The server returned invalid model data. Retry the download.")
                }
            }
            try manager.moveItem(at: url, to: staging.appending(path: file))
        }
        try Task.checkCancellation()
        if manager.fileExists(atPath: Self.directory.path) { try manager.removeItem(at: Self.directory) }
        try manager.moveItem(at: staging, to: Self.directory)
    }

    private func verifyWeights(at url: URL) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var digest = SHA256()
        while let block = try handle.read(upToCount: 2 * 1024 * 1024), !block.isEmpty {
            try Task.checkCancellation()
            digest.update(data: block)
        }
        let hex = digest.finalize().map { String(format: "%02x", $0) }.joined()
        guard hex == Self.weightsDigest else {
            throw CoachError.unavailable("The weights didn’t pass the integrity check. Please download again.")
        }
    }

    func remove() throws {
        if FileManager.default.fileExists(atPath: Self.directory.path) {
            try FileManager.default.removeItem(at: Self.directory)
        }
    }
}

private final class DownloadMeter: NSObject, URLSessionDownloadDelegate {
    let report: GemmaFiles.Status
    let isWeights: Bool

    init(report: @escaping GemmaFiles.Status, isWeights: Bool) {
        self.report = report
        self.isWeights = isWeights
        super.init()
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        // The async download call owns the temporary file.
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        let unit: Int64 = 4_000_000
        guard isWeights, totalBytesWritten / unit > (totalBytesWritten - bytesWritten) / unit else { return }
        report("Downloading weights · \(totalBytesWritten / 1_000_000) MB of about 733 MB")
    }
}
