import SwiftUI

struct HunterFieldLesson: Identifiable {
    let title: String
    let symbol: String
    let summary: String
    let topics: [HunterLessonTopic]
    var id: String { title }

    static let library = [
        Self(title: "Reading a spectrum", symbol: "waveform.path", summary: "Peaks, noise, and the frequency axis.", topics: [
            .init(title: "Axes show frequency and power", detail: "A sweep divides a range into frequency bins and estimates power in each one. Wide signals span several bins. Narrow carriers may occupy only one or two."),
            .init(title: "Look above the floor", detail: "SignalHunter estimates the floor from the 25th percentile of bin levels. The detection threshold adds your selected margin to it. Stronger noise or higher gain can raise the baseline."),
            .init(title: "Track bursts over time", detail: "In the waterfall, each row is a sweep. Short vertical marks suggest intermittent activity. A persistent column suggests activity near the same frequency over multiple sweeps.")
        ]),
        Self(title: "Bluetooth LE", symbol: "dot.radiowaves.left.and.right", summary: "Advertisements, RSSI, and conditions.", topics: [
            .init(title: "Advertisements", detail: "Nearby discoverable devices can broadcast short messages. SignalHunter displays RSSI and the advertised name when iOS provides one."),
            .init(title: "RSSI in practice", detail: "A reading closer to zero usually reflects a stronger received signal. Your hand, walls, device orientation, and transmission power can move the reading considerably.")
        ]),
        Self(title: "Surveying with RTL-SDR", symbol: "antenna.radiowaves.left.and.right", summary: "Power sweeps, receiver settings, and comparisons.", topics: [
            .init(title: "Receive-only measurements", detail: "An RTL-SDR station samples a band and sends relative power bins. Wide sweeps stitch short frequency segments together, so the full view is gathered over time."),
            .init(title: "Repeat a survey consistently", detail: "Use the same receiver, antenna, gain, and settings. Write down the location, antenna placement, weather, and time for each observation."),
            .init(title: "Understand comparisons", detail: "The journal compares observations of the same source and band. Receiver power is relative. A peak classification describes its likely band, without identifying the sender.")
        ]),
        Self(title: "Common RF bands", symbol: "list.bullet.rectangle", summary: "Broadcast, aviation, weather, and shared spectrum.", topics: [
            .init(title: "FM broadcast", detail: "Commercial FM occupies wide channels that are easy to recognize around populated areas. Official channel centers depend on the local channel plan."),
            .init(title: "Aviation and weather", detail: "VHF airband contains civil aviation services. U.S. NOAA Weather Radio uses seven nearby VHF channels. The reference directory provides nominal centers."),
            .init(title: "Personal and ISM", detail: "Selected U.S. UHF channels support personal radio. The U.S. 915 MHz ISM band can contain many kinds of sensors and short bursts. Frequencies, permitted uses, and allocations vary around the world.")
        ])
    ]
}

struct HunterLessonTopic: Identifiable {
    var id: String { title }
    let title: String
    let detail: String
}

struct HunterGuide: View {
    let openBand: (HunterBand) -> Void
    @State private var lesson: HunterFieldLesson?
    @State private var directory = false
    @State private var calculator = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HunterPageHeader(title: "RF field guide", subtitle: "Learn to read and compare radio measurements.")
                item("Channel Directory", "Search nominal centers and channel numbers.", "point.3.connected.trianglepath.dotted") {
                    directory = true
                }
                item("RF Calculator", "Wavelength, quarter-wave length, and path loss.", "function") {
                    calculator = true
                }
                HunterSectionHeading(title: "Field notes")
                ForEach(HunterFieldLesson.library) { entry in
                    item(entry.title, entry.summary, entry.symbol) { lesson = entry }
                }
            }
            .hunterPage()
        }
        .sheet(item: $lesson) { entry in HunterLessonScreen(lesson: entry) }
        .sheet(isPresented: $directory) {
            HunterDirectoryScreen { band in
                directory = false
                openBand(band)
            }
        }
        .sheet(isPresented: $calculator) { HunterRFCalculator() }
    }

    private func item(_ title: String, _ detail: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 19))
                    .foregroundStyle(HunterAppearance.cyan)
                    .frame(width: 43, height: 43)
                    .background(HunterAppearance.cyan.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(HunterAppearance.strong(19))
                    Text(detail).font(HunterAppearance.body(15)).foregroundStyle(HunterAppearance.muted)
                }
                Spacer(minLength: 3)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(HunterAppearance.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(13).hunterGlass(radius: 16)
        }
        .buttonStyle(.plain)
    }
}

struct HunterLessonScreen: View {
    let lesson: HunterFieldLesson
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HunterPageHeader(title: lesson.title, subtitle: lesson.summary)
                    ForEach(lesson.topics) { topic in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(topic.title).font(HunterAppearance.strong(21)).accessibilityAddTraits(.isHeader)
                            Text(topic.detail).font(HunterAppearance.body()).foregroundStyle(HunterAppearance.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(15).hunterGlass()
                    }
                }
                .hunterPage()
            }
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "Field guide") { dismiss() } }
        }
    }
}

struct HunterDirectoryScreen: View {
    let openBand: (HunterBand) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var plan = HunterChannelPlan.broadcast
    @State private var query = ""
    @State private var limit = 70
    @State private var selection: HunterReferenceChannel?

    private var results: [HunterReferenceChannel] { HunterChannelDirectory.search(query, plan: plan) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HunterPageHeader(title: "Channel directory", subtitle: "Look up reference frequencies.")
                    controls
                    HunterSectionHeading(title: "Channel centers", detail: "\(results.count) MATCHES")
                    if results.isEmpty {
                        HunterEmptyCard(symbol: "magnifyingglass", title: "No matching frequencies",
                                        detail: "Try a shorter frequency or channel number.")
                    }
                    LazyVStack(spacing: 6) {
                        ForEach(results.prefix(limit)) { channel in
                            Button { selection = channel } label: { channelRow(channel) }
                                .buttonStyle(.plain)
                        }
                    }
                    if results.count > limit {
                        Button("Show More Channels") { limit += 70 }.buttonStyle(HunterPrimaryStyle(filled: false))
                    }
                }
                .hunterPage()
            }
            .scrollDismissesKeyboard(.interactively)
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "RF reference") { dismiss() } }
            .sheet(item: $selection) { channel in
                HunterChannelDetail(channel: channel) { band in
                    selection = nil
                    openBand(band)
                }
            }
            .onChange(of: query) { _, _ in limit = 70 }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Menu {
                ForEach(HunterChannelPlan.allCases) { value in
                    Button {
                        plan = value
                        query = ""
                        limit = 70
                    } label: {
                        if plan == value { Label(value.title, systemImage: "checkmark") }
                        else { Text(value.title) }
                    }
                }
            } label: {
                HStack {
                    Text(plan.title).font(HunterAppearance.strong(20))
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").foregroundStyle(HunterAppearance.cyan)
                }
            }
            Text(plan.explanation).font(HunterAppearance.body(15)).foregroundStyle(HunterAppearance.muted)
            if let url = plan.source {
                Link("Open reference source", destination: url).font(HunterAppearance.strong(15))
            }
            HunterFormField(title: "Frequency or channel", prompt: "Search this plan", value: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .padding(14).hunterGlass(highlighted: true)
    }

    private func channelRow(_ value: HunterReferenceChannel) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(value.display).font(HunterAppearance.mono(14)).foregroundStyle(HunterAppearance.cyan)
                Text(value.label).font(HunterAppearance.body(14)).foregroundStyle(HunterAppearance.muted)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                .foregroundStyle(HunterAppearance.muted)
        }
        .padding(12).hunterGlass(radius: 13)
    }
}

struct HunterChannelDetail: View {
    let channel: HunterReferenceChannel
    let openBand: (HunterBand) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    HunterPageHeader(title: channel.display, subtitle: channel.label)
                    HunterEmptyCard(symbol: "waveform", title: channel.plan.title, detail: channel.plan.explanation)
                    ShareLink(item: channel.display) {
                        Label("Share Frequency", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(HunterPrimaryStyle(filled: false))
                    if let band = channel.plan.band {
                        Button("Open \(band.title) in Scanner") { openBand(band) }
                            .buttonStyle(HunterPrimaryStyle())
                    }
                }
                .hunterPage()
            }
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "Channel details") { dismiss() } }
        }
    }
}

struct HunterRFCalculator: View {
    @Environment(\.dismiss) private var dismiss
    @State private var frequency = "100"
    @State private var distance = "1"

    private var mhz: Double? { positive(frequency) }
    private var km: Double? { positive(distance) }
    private var wavelength: Double? { mhz.map { 299.792458 / $0 } }
    private var pathLoss: Double? {
        guard let mhz, let km else { return nil }
        return 32.4478 + 20 * log10(mhz) + 20 * log10(km)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    HunterPageHeader(title: "RF calculator", subtitle: "Estimate wavelength and ideal free-space path loss.")
                    HunterFormField(title: "Frequency in MHz", prompt: "100", value: $frequency)
                        .keyboardType(.decimalPad)
                    HunterFormField(title: "Distance in km", prompt: "1", value: $distance)
                        .keyboardType(.decimalPad)
                    VStack(spacing: 12) {
                        HunterKeyValue(name: "Wavelength", value: reading(wavelength, unit: "m"))
                        HunterKeyValue(name: "Quarter wavelength", value: reading(wavelength.map { $0 / 4 }, unit: "m"))
                        HunterKeyValue(name: "Free-space path loss", value: reading(pathLoss, unit: "dB"))
                    }
                    .padding(15).hunterGlass(highlighted: true)
                    Text("Use a positive frequency and distance. Free-space loss assumes an unobstructed path.")
                        .font(HunterAppearance.body()).foregroundStyle(HunterAppearance.muted)
                    Button("Reset Inputs") {
                        frequency = "100"
                        distance = "1"
                    }
                    .buttonStyle(HunterPrimaryStyle(filled: false))
                }
                .hunterPage()
            }
            .scrollDismissesKeyboard(.interactively)
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "RF tools") { dismiss() } }
        }
    }

    private func positive(_ value: String) -> Double? {
        guard let raw = Double(value.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")), raw.isFinite, (0.000001...1_000_000_000).contains(raw) else { return nil }
        return raw
    }

    private func reading(_ value: Double?, unit: String) -> String {
        value.map { String(format: "%.4g %@", locale: HunterFormat.locale, $0, unit) } ?? "—"
    }
}
