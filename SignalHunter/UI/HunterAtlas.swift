import SwiftUI
import MapKit

struct HunterAtlas: View {
    let archive: HunterArchive
    let openJournal: () -> Void
    @State private var position = MapCameraPosition.automatic
    @State private var selection: UUID?
    @State private var detail: HunterCapture?
    @State private var source: HunterSource?
    @State private var trainingError = false

    private var mapped: [HunterCapture] {
        archive.captures.filter { capture in
            capture.point != nil && (source.map { capture.source == $0 } ?? true)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HunterPageHeader(title: "Observation map", subtitle: "Browse surveys with a saved location.")
                sourceMenu
                if mapped.isEmpty {
                    HunterEmptyCard(symbol: "mappin.slash", title: "No pinned observations",
                                    detail: "Attach a location to a live survey, or explore the map with simulated observations.")
                    Button("Load Training Surveys", action: loadTraining).buttonStyle(HunterPrimaryStyle())
                        .accessibilityIdentifier("map-load-training")
                    Button("Open Journal", action: openJournal).buttonStyle(HunterPrimaryStyle(filled: false))
                } else {
                    map
                    if let selection, let capture = archive.capture(selection) {
                        Button { detail = capture } label: { HunterCaptureRow(capture: capture) }.buttonStyle(.plain)
                    }
                    HunterSectionHeading(title: "Pinned surveys", detail: "\(mapped.count) LOCATIONS")
                    ForEach(mapped) { capture in
                        Button { focus(capture) } label: { HunterCaptureRow(capture: capture) }
                            .buttonStyle(.plain)
                            .accessibilityHint("Show this observation on the map")
                    }
                }
            }
            .hunterPage()
        }
        .sheet(item: $detail) { HunterCaptureDetail(archive: archive, id: $0.id) }
        .alert("Training surveys could not be saved", isPresented: $trainingError) {
            Button("OK", role: .cancel) {}
        }
        .onChange(of: source) { _, _ in
            selection = nil
            position = .automatic
        }
    }

    private var sourceMenu: some View {
        Menu {
            Button("All survey sources") { source = nil }
            Button("Training") { source = .training }
            Button("Bluetooth LE") { source = .bluetooth }
            Button("RTL-SDR") { source = .receiver }
        } label: {
            Label(source?.title ?? "All survey sources", systemImage: "line.3.horizontal.decrease")
                .font(HunterAppearance.strong(15))
                .padding(.horizontal, 12).frame(minHeight: 44)
                .hunterGlass(radius: 13)
        }
    }

    private var map: some View {
        Map(position: $position, selection: $selection) {
            ForEach(mapped) { capture in
                if let point = capture.point {
                    Marker(capture.title, systemImage: capture.source.symbol, coordinate: point.coordinate)
                        .tint(capture.source == .training ? HunterAppearance.warm : HunterAppearance.cyan)
                        .tag(capture.id)
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .mapControls { MapCompass(); MapScaleView() }
        .frame(height: 345)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(alignment: .topTrailing) {
            HunterIconButton(icon: "viewfinder", title: "Fit all observations") {
                selection = nil
                position = .automatic
            }
            .padding(8)
        }
        .hunterGlass(radius: 18)
    }

    private func loadTraining() {
        do {
            try archive.addTrainingSurveys()
            source = nil
            position = .automatic
        } catch { trainingError = true }
    }

    private func focus(_ capture: HunterCapture) {
        guard let point = capture.point else { return }
        selection = capture.id
        position = .region(MKCoordinateRegion(center: point.coordinate, latitudinalMeters: 2_000, longitudinalMeters: 2_000))
    }
}
