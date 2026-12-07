import Foundation
import Observation

@MainActor
@Observable
final class HunterArchive {
    private(set) var captures: [HunterCapture] = []
    private(set) var loadFailure: String?
    private let file: URL

    init(file: URL? = nil) {
        let directory = URL.applicationSupportDirectory.appending(path: "SignalHunter", directoryHint: .isDirectory)
        self.file = file ?? directory.appending(path: "Observations.json")
        restore()
    }

    func restore() {
        do {
            captures = try JSONDecoder().decode([HunterCapture].self, from: Data(contentsOf: file))
            loadFailure = nil
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            captures = []
            loadFailure = nil
        } catch {
            loadFailure = "The journal could not be opened. Existing data was preserved."
        }
    }

    func save(_ capture: HunterCapture) throws {
        var updated = captures
        if let index = updated.firstIndex(where: { $0.id == capture.id }) {
            updated[index] = capture
        } else {
            updated.insert(capture, at: 0)
        }
        try commit(updated)
    }

    func addTrainingSurveys() throws {
        let examples = HunterTrainingSurveys.examples().filter { example in
            !captures.contains { $0.id == example.id }
        }
        if !examples.isEmpty { try commit((captures + examples).sorted { $0.createdAt > $1.createdAt }) }
    }

    func remove(_ id: UUID) throws {
        try commit(captures.filter { $0.id != id })
    }

    private func commit(_ values: [HunterCapture]) throws {
        guard loadFailure == nil else { throw CocoaError(.fileReadCorruptFile) }
        let data = try JSONEncoder().encode(values)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: [.atomic, .completeFileProtectionUnlessOpen])
        captures = values
    }

    func capture(_ id: UUID) -> HunterCapture? {
        captures.first { $0.id == id }
    }

    var filterSources: [HunterSource] {
        captures.contains(where: { $0.source == .receiver }) ? HunterSource.allCases : HunterSource.scanSources
    }

    func filtered(source: HunterSource?, search: String) -> [HunterCapture] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return captures.filter { capture in
            let matchesSource = source.map { capture.source == $0 } ?? true
            let haystack = [capture.title, capture.notes, capture.subtitle, capture.source.title, capture.point?.label ?? ""]
            return matchesSource && (query.isEmpty || haystack.contains { $0.localizedCaseInsensitiveContains(query) })
        }
    }

    func export(_ values: [HunterCapture]) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "SignalHunter-Observations.csv")
        var rows = ["observation_id,timestamp,title,source,band,latitude,longitude,notes,signal,type,frequency_mhz,level,unit"]
        let formatter = ISO8601DateFormatter()
        for capture in values {
            let common = [
                capture.id.uuidString, formatter.string(from: capture.createdAt), HunterFormat.csv(capture.title),
                HunterFormat.csv(capture.source.title), HunterFormat.csv(capture.band?.title ?? ""),
                capture.point.map { String($0.latitude) } ?? "", capture.point.map { String($0.longitude) } ?? "",
                HunterFormat.csv(capture.notes)
            ]
            if capture.findings.isEmpty {
                rows.append((common + ["", "", "", "", HunterFormat.csv(capture.source.unit)]).joined(separator: ","))
            }
            for finding in capture.findings {
                let details = [
                    HunterFormat.csv(finding.title), HunterFormat.csv(finding.family.rawValue),
                    finding.frequency.map(HunterFormat.frequency) ?? "", String(finding.level),
                    HunterFormat.csv(capture.source.unit)
                ]
                rows.append((common + details).joined(separator: ","))
            }
        }
        try (rows.joined(separator: "\r\n") + "\r\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
