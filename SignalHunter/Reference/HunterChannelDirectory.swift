import Foundation

enum HunterChannelPlan: String, CaseIterable, Identifiable {
    case broadcast, aviation, weather, bluetooth
    var id: String { rawValue }

    var title: String {
        switch self {
        case .broadcast: "U.S. FM Broadcast"
        case .aviation: "VHF Aviation Raster"
        case .weather: "NOAA Weather Radio"
        case .bluetooth: "Bluetooth LE Channels"
        }
    }

    var explanation: String {
        switch self {
        case .broadcast: "U.S. broadcast channel centers at 200 kHz spacing."
        case .aviation: "Nominal 25 kHz frequency grid. Individual assignments and narrower channel plans vary by region."
        case .weather: "Seven designated U.S. National Weather Service carrier frequencies."
        case .bluetooth: "The 2.4 GHz LE channel map. iOS does not report the channel number with advertisement RSSI."
        }
    }

    var band: HunterBand? {
        switch self {
        case .broadcast: .broadcast
        case .aviation: .aviation
        case .weather: .weather
        case .bluetooth: nil
        }
    }

    var source: URL? {
        switch self {
        case .broadcast: URL(string: "https://docs.fcc.gov/public/attachments/FCC-04-99A2.pdf")
        case .aviation: URL(string: "https://docs.fcc.gov/public/attachments/DA-99-311A1.pdf")
        case .weather: URL(string: "https://www.weather.gov/gyx/nwrhist.html")
        case .bluetooth: URL(string: "https://www.bluetooth.com/bluetooth-le-primer/")
        }
    }
}

struct HunterReferenceChannel: Identifiable {
    let plan: HunterChannelPlan
    let label: String
    let frequencyHz: Int
    var id: Int { frequencyHz }
    var megahertz: Double { Double(frequencyHz) / 1_000_000 }
    var display: String { HunterFormat.frequency(megahertz) + " MHz" }
}

enum HunterChannelDirectory {
    static let plans: [HunterChannelPlan: [HunterReferenceChannel]] = [
        .broadcast: broadcastChannels,
        .aviation: aviationChannels,
        .weather: weatherChannels,
        .bluetooth: bluetoothChannels.sorted { $0.frequencyHz < $1.frequencyHz }
    ]

    static func search(_ query: String, plan: HunterChannelPlan) -> [HunterReferenceChannel] {
        let values = plans[plan, default: []]
        let key = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return values }
        return values.filter {
            $0.display.localizedCaseInsensitiveContains(key) || $0.label.localizedCaseInsensitiveContains(key)
        }
    }
}
