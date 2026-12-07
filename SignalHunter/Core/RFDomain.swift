import Foundation
import CoreLocation

enum HunterBand: String, CaseIterable, Codable, Identifiable {
    case broadcast, aviation, weather, uhf, ism
    var id: String { rawValue }

    var title: String {
        switch self {
        case .broadcast: "FM Broadcast"
        case .aviation: "VHF Airband"
        case .weather: "Weather Radio"
        case .uhf: "UHF Personal"
        case .ism: "ISM 915"
        }
    }

    var range: ClosedRange<Double> {
        switch self {
        case .broadcast: 88...108
        case .aviation: 118...137
        case .weather: 162.37...162.58
        case .uhf: 462.50...467.77
        case .ism: 902...928
        }
    }

    var label: String { "\(HunterFormat.frequency(range.lowerBound))–\(HunterFormat.frequency(range.upperBound)) MHz" }

    var family: HunterFamily {
        switch self {
        case .broadcast: .broadcast
        case .aviation: .aviation
        case .weather: .weather
        case .uhf: .personal
        case .ism: .industrial
        }
    }

    var sampleCenters: [Double] {
        switch self {
        case .broadcast: [89.3, 91.7, 95.5, 97.9, 101.1, 104.3, 107.1]
        case .aviation: [119.05, 122.8, 125.25, 128.75, 133.55, 136.1]
        case .weather: [162.4, 162.425, 162.475, 162.525, 162.55]
        case .uhf: [462.56, 462.72, 463.8, 465.4, 467.56, 467.71]
        case .ism: [903.3, 907.5, 910.7, 915.5, 919.1, 922.7, 926.3]
        }
    }

    func frequency(at index: Int, count: Int) -> Double {
        range.lowerBound + (range.upperBound - range.lowerBound) * Double(index) / Double(max(1, count - 1))
    }
}

enum HunterSource: String, CaseIterable, Codable, Identifiable {
    case training, bluetooth, receiver

    // Receiver remains decodable for observations saved by earlier versions.
    static let scanSources: [Self] = [.training, .bluetooth]
    var id: String { rawValue }

    var title: String {
        switch self {
        case .training: "Training"
        case .bluetooth: "Bluetooth LE"
        case .receiver: "RTL-SDR"
        }
    }

    var symbol: String {
        switch self {
        case .training: "waveform.path"
        case .bluetooth: "dot.radiowaves.left.and.right"
        case .receiver: "antenna.radiowaves.left.and.right"
        }
    }

    var explanation: String {
        switch self {
        case .training: "Explore a labeled simulation of radio activity."
        case .bluetooth: "Measure RSSI from nearby advertising Bluetooth LE devices."
        case .receiver: "Archived measurements from an RTL-SDR station."
        }
    }

    var unit: String { self == .bluetooth ? "dBm RSSI" : "dB relative" }
}

enum HunterFamily: String, CaseIterable, Codable, Identifiable {
    case broadcast = "FM broadcast"
    case aviation = "VHF aviation"
    case weather = "Weather radio"
    case personal = "Personal radio"
    case industrial = "ISM activity"
    case bluetooth = "Bluetooth LE"
    case unknown = "Unclassified"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .broadcast: "radio"
        case .aviation: "airplane"
        case .weather: "cloud.sun"
        case .personal: "walkie.talkie"
        case .industrial: "sensor"
        case .bluetooth: "dot.radiowaves.left.and.right"
        case .unknown: "waveform"
        }
    }
}

struct HunterSweep: Codable, Equatable {
    let band: HunterBand
    let bins: [Double]
    let timestamp: Date
}

struct HunterFinding: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let frequency: Double?
    let level: Double
    let family: HunterFamily
    let timestamp: Date
}

struct HunterPoint: Codable, Equatable {
    let latitude: Double
    let longitude: Double

    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }

    var label: String {
        let lat = String(format: "%.4f° %@", locale: HunterFormat.locale, abs(latitude), latitude >= 0 ? "N" : "S")
        let lon = String(format: "%.4f° %@", locale: HunterFormat.locale, abs(longitude), longitude >= 0 ? "E" : "W")
        return "\(lat) · \(lon)"
    }
}

struct HunterCapture: Codable, Identifiable, Equatable {
    var id = UUID()
    let createdAt: Date
    let source: HunterSource
    let band: HunterBand?
    var title: String
    var notes: String
    var point: HunterPoint?
    let findings: [HunterFinding]
    let sweeps: [HunterSweep]
    let floor: Double?

    var strongest: HunterFinding? { findings.max { $0.level < $1.level } }
    var subtitle: String { band?.title ?? source.title }

    var occupancy: Double? {
        guard let floor, let latest = sweeps.last, !latest.bins.isEmpty else { return nil }
        return Double(latest.bins.filter { $0 >= floor + 10 }.count) / Double(latest.bins.count)
    }
}

enum HunterFormat {
    static let locale = Locale(identifier: "en_US_POSIX")

    static func frequency(_ value: Double) -> String {
        var label = String(format: "%.4f", locale: locale, value)
        while label.last == "0" { label.removeLast() }
        if label.last == "." { label.removeLast() }
        return label
    }

    static func level(_ value: Double) -> String {
        String(format: "%.0f", locale: locale, value)
    }

    static func date(_ value: Date) -> String {
        value.formatted(.dateTime.locale(Locale(identifier: "en_US")).month(.abbreviated).day().hour().minute())
    }

    static func percent(_ fraction: Double) -> String {
        "\(Int((fraction * 100).rounded()))%"
    }

    static func elapsed(_ seconds: Double) -> String {
        let whole = Int(max(0, seconds))
        return String(format: "%02d:%02d", locale: locale, whole / 60, whole % 60)
    }

    static func csv(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        let prefix = value.trimmingCharacters(in: .whitespacesAndNewlines).first
        let text = prefix.map { "=+-@".contains($0) } == true ? "'" + escaped : escaped
        return "\"\(text)\""
    }
}

enum HunterAnalysis {
    static func percentile(_ bins: [Double], fraction: Double) -> Double? {
        let sorted = bins.sorted()
        guard !sorted.isEmpty else { return nil }
        return sorted[Int(Double(sorted.count - 1) * min(max(fraction, 0), 1))]
    }

    static func floor(_ sweep: HunterSweep?) -> Double? {
        sweep.flatMap { percentile($0.bins, fraction: 0.25) }
    }

    static func peaks(in sweep: HunterSweep, margin: Double) -> [HunterFinding] {
        let bins = sweep.bins
        guard bins.count >= 3, let floor = floor(sweep) else { return [] }
        let candidates = bins.indices.filter { index in
            bins[index] >= floor + margin &&
            (index == bins.startIndex || bins[index] > bins[index - 1]) &&
            (index == bins.count - 1 || bins[index] >= bins[index + 1])
        }.sorted { bins[$0] > bins[$1] }
        var accepted: [Int] = []
        let guardBins = sweep.band == .broadcast ? max(1, (bins.count - 1) / 100 - 1) : 1
        for index in candidates where accepted.count < 12 {
            if accepted.allSatisfy({ abs($0 - index) > guardBins }) { accepted.append(index) }
        }
        return accepted.map { index in
            let frequency = sweep.band.frequency(at: index, count: bins.count)
            let family = classify(frequency, within: sweep.band)
            return HunterFinding(
                id: "\(sweep.band.rawValue)-\(index)",
                title: family.rawValue,
                frequency: frequency,
                level: bins[index],
                family: family,
                timestamp: sweep.timestamp
            )
        }
    }

    static func classify(_ frequency: Double, within band: HunterBand) -> HunterFamily {
        guard band.range.contains(frequency) else { return .unknown }
        if band == .weather {
            let nearest = (frequency / 0.025).rounded() * 0.025
            return (162.4...162.5501).contains(nearest) && abs(nearest - frequency) < 0.006 ? .weather : .unknown
        }
        if band == .uhf {
            let centers = [462.55, 462.725, 467.55, 467.725]
            return (centers[0]...centers[1]).contains(frequency) ||
                (centers[2]...centers[3]).contains(frequency) ? .personal : .unknown
        }
        return band.family
    }

    static func normalized(_ level: Double, range: ClosedRange<Double>) -> Double {
        min(max((level - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
    }

    static func displayRange(_ bins: [Double]) -> ClosedRange<Double> {
        let floor = (percentile(bins, fraction: 0.1) ?? -96) - 5
        return floor...max(floor + 55, (bins.max() ?? floor + 55) + 4)
    }

    static func training(_ band: HunterBand, step: Int, now: Date = .now) -> HunterSweep {
        let count = 241
        let phase = Double(step)
        let span = band.range.upperBound - band.range.lowerBound
        let bins = (0..<count).map { index -> Double in
            let x = Double(index)
            let wave = sin(x * 1.72 + phase * 0.23) * 2.3 + cos(x * 0.31 - phase * 0.13) * 2.4
            let hash = sin(x * 11.9898 + phase * 3.233) * 43758.5453
            let noise = -96 + wave + (hash - hash.rounded(.down)) * 6
            let frequency = band.frequency(at: index, count: count)
            return band.sampleCenters.enumerated().reduce(noise) { power, item in
                let width = span * (0.004 + Double(item.offset % 3) * 0.0022)
                let distance = (frequency - item.element) / width
                let strength = Double(52 - item.offset % 4 * 8) + sin(phase * 0.09 + Double(item.offset)) * 6
                return power + strength * exp(-0.5 * distance * distance)
            }
        }
        return HunterSweep(band: band, bins: bins, timestamp: now)
    }
}
