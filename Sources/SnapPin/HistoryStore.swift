import AppKit

final class HistoryStore {
    struct Entry {
        let fileURL: URL
        let modifiedAt: Date

        var image: NSImage? {
            NSImage(contentsOf: fileURL)
        }
    }

    enum StoreError: LocalizedError {
        case imageConversionFailed

        var errorDescription: String? {
            switch self {
            case .imageConversionFailed:
                return "画像をPNG形式に変換できませんでした。"
            }
        }
    }

    struct ExportFailure {
        let entry: Entry
        let error: Error
    }

    struct ExportResult {
        let savedURLs: [URL]
        let failures: [ExportFailure]
    }

    private let fileManager: FileManager
    private let historyDirectory: URL
    private let maximumEntryCount: Int

    init(fileManager: FileManager = .default, maximumEntryCount: Int = 50) {
        self.fileManager = fileManager
        self.maximumEntryCount = max(1, maximumEntryCount)
        historyDirectory = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/SnapPin/history", isDirectory: true)
    }

    @discardableResult
    func save(_ image: NSImage) throws -> Entry {
        try createHistoryDirectoryIfNeeded()

        guard let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            throw StoreError.imageConversionFailed
        }

        let fileName = "\(Int(Date().timeIntervalSince1970 * 1_000))-\(UUID().uuidString).png"
        let fileURL = historyDirectory.appendingPathComponent(fileName, isDirectory: false)
        try pngData.write(to: fileURL, options: .atomic)

        let entries = try loadEntries()
        for oldEntry in entries.dropFirst(maximumEntryCount) {
            try fileManager.removeItem(at: oldEntry.fileURL)
        }

        let modifiedAt = try fileURL.resourceValues(forKeys: [.contentModificationDateKey])
            .contentModificationDate ?? Date()
        return Entry(fileURL: fileURL, modifiedAt: modifiedAt)
    }

    func loadEntries() throws -> [Entry] {
        try createHistoryDirectoryIfNeeded()
        let urls = try fileManager.contentsOfDirectory(
            at: historyDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        )

        let entries = try urls.compactMap { url -> Entry? in
            guard url.pathExtension.lowercased() == "png" else { return nil }
            let values = try url.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey])
            guard values.isRegularFile == true else { return nil }
            return Entry(fileURL: url, modifiedAt: values.contentModificationDate ?? .distantPast)
        }

        return entries.sorted { lhs, rhs in
            if lhs.modifiedAt == rhs.modifiedAt {
                return lhs.fileURL.lastPathComponent > rhs.fileURL.lastPathComponent
            }
            return lhs.modifiedAt > rhs.modifiedAt
        }
    }

    func removeAll() throws {
        for entry in try loadEntries() {
            try fileManager.removeItem(at: entry.fileURL)
        }
    }

    func export(_ entries: [Entry], to directoryURL: URL) -> ExportResult {
        var savedURLs: [URL] = []
        var failures: [ExportFailure] = []

        for entry in entries {
            do {
                let destinationURL = availableExportURL(
                    in: directoryURL,
                    modifiedAt: entry.modifiedAt
                )
                try fileManager.copyItem(at: entry.fileURL, to: destinationURL)
                savedURLs.append(destinationURL)
            } catch {
                failures.append(ExportFailure(entry: entry, error: error))
            }
        }

        return ExportResult(savedURLs: savedURLs, failures: failures)
    }

    private func createHistoryDirectoryIfNeeded() throws {
        try fileManager.createDirectory(
            at: historyDirectory,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    private func availableExportURL(in directoryURL: URL, modifiedAt: Date) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let baseName = "SnapPin-\(formatter.string(from: modifiedAt))"

        var number = 1
        while true {
            let suffix = number == 1 ? "" : "-\(number)"
            let fileName = "\(baseName)\(suffix).png"
            let candidate = directoryURL.appendingPathComponent(fileName, isDirectory: false)
            if !fileManager.fileExists(atPath: candidate.path) {
                return candidate
            }
            number += 1
        }
    }
}
