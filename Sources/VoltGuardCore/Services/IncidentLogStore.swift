import Foundation

public final class IncidentLogStore: IncidentStoring {
    private let fileURL: URL
    private let maxEntries: Int

    public init(fileURL: URL? = nil, maxEntries: Int = 50) {
        self.maxEntries = maxEntries
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.fileURL = appSupport
                .appendingPathComponent("VoltGuard", isDirectory: true)
                .appendingPathComponent("incidents.json")
        }
    }

    public func load() -> [IncidentEvent] {
        guard let data = try? Data(contentsOf: fileURL) else {
            return []
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([IncidentEvent].self, from: data)) ?? []
    }

    public func save(_ events: [IncidentEvent]) {
        let trimmed = Array(events.prefix(maxEntries))
        let directory = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        if let data = try? encoder.encode(trimmed) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
