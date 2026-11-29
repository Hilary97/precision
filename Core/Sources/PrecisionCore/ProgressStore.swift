import Foundation

/// Storage for the player's progress.
public protocol ProgressStore: Sendable {
    func load() throws -> Progress
    func save(_ progress: Progress) throws
}

/// Stores progress as JSON on disk.
///
/// A missing or unreadable file is not an error the player should ever see: it means "no
/// history yet", so both cases load as empty progress and the app keeps working.
public struct JSONProgressStore: ProgressStore {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// The store the app uses: `Application Support/Precision/progress.json`.
    public static func inApplicationSupport(fileName: String = "progress.json") -> JSONProgressStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return JSONProgressStore(
            fileURL: base.appendingPathComponent("Precision", isDirectory: true)
                .appendingPathComponent(fileName)
        )
    }

    public func load() throws -> Progress {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return .empty }
        let data = try Data(contentsOf: fileURL)
        return (try? Self.decoder.decode(Progress.self, from: data)) ?? .empty
    }

    public func save(_ progress: Progress) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try Self.encoder.encode(progress)
        try data.write(to: fileURL, options: .atomic)
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

/// In-memory store for previews and tests that must not touch the disk.
public final class MemoryProgressStore: ProgressStore, @unchecked Sendable {
    private let lock = NSLock()
    private var progress: Progress

    public init(progress: Progress = .empty) {
        self.progress = progress
    }

    public func load() throws -> Progress {
        lock.lock()
        defer { lock.unlock() }
        return progress
    }

    public func save(_ progress: Progress) throws {
        lock.lock()
        defer { lock.unlock() }
        self.progress = progress
    }
}
