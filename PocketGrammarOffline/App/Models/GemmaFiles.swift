import Foundation
import CryptoKit

/// Read the pinned model directly from the signed app bundle.
enum GemmaFiles {
    static let repository = "https://huggingface.co/mlx-community/gemma-3-1b-it-qat-4bit"
    private static let digest = "b6010f6b03a83f973ca8708eb5784d5b0f80c0e7e9143dbb4c95d0eefe39c837"
    static let requiredFiles = [
        "config.json", "added_tokens.json", "special_tokens_map.json",
        "tokenizer_config.json", "tokenizer.json", "model.safetensors.index.json",
        "model.safetensors"
    ]

    static var directory: URL {
        Bundle.main.bundleURL.appending(path: "Gemma", directoryHint: .isDirectory)
    }

    static func present(at folder: URL) -> Bool {
        requiredFiles.allSatisfy { name in
            let url = folder.appending(path: name)
            guard let info = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  info.isRegularFile == true, let size = info.fileSize else { return false }
            // Detect an unmaterialized Git LFS pointer before reading the model.
            return size > (name == "model.safetensors" ? 1_000_000 : 0)
        }
    }

    static var installed: Bool { present(at: directory) }

    static var hasShaders: Bool {
        Bundle.main.url(forResource: "mlx", withExtension: "metallib") != nil
    }

    static func validate(at folder: URL) throws {
        guard present(at: folder) else { throw CoachError.notInstalled }
        for file in requiredFiles where file.hasSuffix(".json") {
            try Task.checkCancellation()
            let data = try Data(contentsOf: folder.appending(path: file), options: .mappedIfSafe)
            guard try JSONSerialization.jsonObject(with: data) is [String: Any] else {
                throw CoachError.unavailable("Invalid model configuration in \(file). Rebuild with verified files.")
            }
        }
        let handle = try FileHandle(forReadingFrom: folder.appending(path: "model.safetensors"))
        defer { try? handle.close() }
        var sha = SHA256()
        while let data = try handle.read(upToCount: 2 * 1024 * 1024), !data.isEmpty {
            try Task.checkCancellation()
            sha.update(data: data)
        }
        guard sha.finalize().map({ String(format: "%02x", $0) }).joined() == digest else {
            throw CoachError.unavailable("The bundled Gemma weights failed verification. Rebuild with verified files.")
        }
    }
}
