import SwiftUI

struct HunterComparisonScreen: View {
    let archive: HunterArchive
    @Environment(\.dismiss) private var dismiss
    @State private var firstID: UUID?
    @State private var secondID: UUID?

    private var first: HunterCapture? { firstID.flatMap { archive.capture($0) } }
    private var second: HunterCapture? { secondID.flatMap { archive.capture($0) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    HunterPageHeader(title: "Compare surveys", subtitle: "Compare two observations of the same band and source.")
                    if archive.captures.count < 2 {
                        HunterEmptyCard(symbol: "arrow.left.arrow.right", title: "Two observations needed",
                                        detail: "Save another survey of the same band to compare signal counts and strength.")
                    } else {
                        selection(label: "First observation", value: first, choices: archive.captures) { value in
                            firstID = value.id
                            secondID = candidates(for: value).first?.id
                        }
                        if let first {
                            let matches = candidates(for: first)
                            if matches.isEmpty {
                                HunterEmptyCard(symbol: "line.3.horizontal.decrease", title: "No matching observations",
                                                detail: "Choose another first observation or record the same band and source again.")
                            } else {
                                selection(label: "Second observation", value: second, choices: matches) { secondID = $0.id }
                            }
                        }
                        if let first, let second {
                            comparison(first, second)
                        }
                    }
                }
                .hunterPage()
            }
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "Compare") { dismiss() } }
            .onAppear(perform: initialSelection)
        }
    }

    private func candidates(for capture: HunterCapture) -> [HunterCapture] {
        archive.captures.filter { $0.id != capture.id && $0.source == capture.source && $0.band == capture.band }
    }

    private func initialSelection() {
        guard firstID == nil else { return }
        if let initial = archive.captures.first(where: { !candidates(for: $0).isEmpty }) ?? archive.captures.first {
            firstID = initial.id
            secondID = candidates(for: initial).first?.id
        }
    }

    private func selection(
        label: String, value: HunterCapture?, choices: [HunterCapture], select: @escaping (HunterCapture) -> Void
    ) -> some View {
        Menu {
            ForEach(choices) { capture in
                Button { select(capture) } label: {
                    let text = "\(capture.title) · \(HunterFormat.date(capture.createdAt))"
                    if value?.id == capture.id { Label(text, systemImage: "checkmark") }
                    else { Text(text) }
                }
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(label).font(HunterAppearance.body(14)).foregroundStyle(HunterAppearance.muted)
                    Text(value?.title ?? "Choose observation").font(HunterAppearance.strong(19))
                    if let value {
                        Text(HunterFormat.date(value.createdAt)).font(HunterAppearance.body(13)).foregroundStyle(HunterAppearance.muted)
                    }
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down").foregroundStyle(HunterAppearance.cyan)
            }
            .padding(14).hunterGlass()
        }
    }

    private func comparison(_ initial: HunterCapture, _ recent: HunterCapture) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HunterSectionHeading(title: "Signal activity", detail: initial.source.title.uppercased())
            metric("Detected signals", "\(initial.findings.count)", "\(recent.findings.count)")
            metric("Strongest signal", level(initial.strongest?.level), level(recent.strongest?.level))
            if initial.source != .bluetooth {
                metric("Noise floor", level(initial.floor), level(recent.floor))
                metric("Bins above floor +10 dB", initial.occupancy.map(HunterFormat.percent) ?? "—",
                       recent.occupancy.map(HunterFormat.percent) ?? "—")
            }
            metric("Saved location", initial.point?.label ?? "—", recent.point?.label ?? "—")
            Text("First observation is on the left. \(initial.source == .bluetooth ? "RSSI is in dBm." : "Power is relative to the receiver. Keep gain and antenna settings consistent when comparing surveys.")")
                .font(HunterAppearance.body(14)).foregroundStyle(HunterAppearance.muted)
        }
        .padding(15).hunterGlass(highlighted: true)
    }

    private func metric(_ label: String, _ left: String, _ right: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(HunterAppearance.body(15)).foregroundStyle(HunterAppearance.muted)
            HStack(alignment: .top, spacing: 12) {
                Text(left).frame(maxWidth: .infinity, alignment: .leading)
                Text(right).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(HunterAppearance.strong(17))
            Divider()
        }
        .accessibilityElement(children: .combine)
    }

    private func level(_ raw: Double?) -> String { raw.map(HunterFormat.level) ?? "—" }
}
