import Foundation

enum HunterTrainingSurveys {
    static func examples(at now: Date = .now) -> [HunterCapture] {
        [
            make(id: "580CEAE5-C854-4F56-B057-E6A7E3558FE2", title: "Training · City overlook",
                 point: HunterPoint(latitude: 37.8024, longitude: -122.4058), time: now.addingTimeInterval(-3600), site: 0),
            make(id: "9CDAD8BF-E4E5-4C3D-A756-628151643236", title: "Training · Ocean bluff",
                 point: HunterPoint(latitude: 37.7783, longitude: -122.5134), time: now.addingTimeInterval(-1800), site: 1),
            make(id: "7EB97C95-1AD0-47D8-8C6C-99D49453BEB2", title: "Training · Ridge trail",
                 point: HunterPoint(latitude: 37.7541, longitude: -122.4460), time: now, site: 2)
        ]
        .reversed()
    }

    private static func make(id: String, title: String, point: HunterPoint, time: Date, site: Int) -> HunterCapture {
        let band = HunterBand.broadcast
        let sweeps = (0..<24).map { index in
            let timestamp = time.addingTimeInterval(Double(index - 23) * 0.4)
            let original = HunterAnalysis.training(band, step: index + site * 21, now: timestamp)
            let bins = original.bins.enumerated().map { position, level in
                let frequency = band.frequency(at: position, count: original.bins.count)
                let gain = 0.9 + 0.11 * Double(site)
                let attenuation = Double(site) * 7.5 * sin(frequency * 0.65 + Double(site))
                return -94 + (level + 94) * gain + attenuation
            }
            return HunterSweep(band: band, bins: bins, timestamp: timestamp)
        }
        let mostRecent = sweeps[23]
        return HunterCapture(
            id: UUID(uuidString: id) ?? UUID(), createdAt: time, source: .training, band: band, title: title,
            notes: "Simulated power readings at an example map location.",
            point: point, findings: HunterAnalysis.peaks(in: mostRecent, margin: 12),
            sweeps: sweeps, floor: HunterAnalysis.floor(mostRecent)
        )
    }
}
