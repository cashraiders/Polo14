import SwiftUI

struct HunterExportItem: Identifiable {
    var id: URL { url }
    let url: URL
}

struct HunterJournal: View {
    let archive: HunterArchive
    let openScanner: () -> Void
    @State private var query = ""
    @State private var source: HunterSource?
    @State private var selected: HunterCapture?
    @State private var compare = false
    @State private var exported: HunterExportItem?
    @State private var message: String?

    private var results: [HunterCapture] { archive.filtered(source: source, search: query) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                HunterPageHeader(title: "Field journal", subtitle: "Saved measurements and signal history.")
                if let error = archive.loadFailure {
                    HunterEmptyCard(symbol: "exclamationmark.triangle", title: "Journal unavailable", detail: error)
                    Button("Retry opening journal") { archive.restore() }.buttonStyle(HunterPrimaryStyle())
                } else if archive.captures.isEmpty {
                    HunterEmptyCard(symbol: "bookmark", title: "No observations yet",
                                    detail: "Run a scan and save the measurements you want to revisit.")
                    Button("Open Scanner", action: openScanner).buttonStyle(HunterPrimaryStyle())
                } else {
                    toolsRow
                    searchField
                    HunterSectionHeading(title: "Observations", detail: "\(results.count) SAVED")
                    if results.isEmpty {
                        HunterEmptyCard(symbol: "magnifyingglass", title: "No matches", detail: "Try a different search or source.")
                    } else {
                        LazyVStack(spacing: 9) {
                            ForEach(results) { capture in
                                Button { selected = capture } label: { HunterCaptureRow(capture: capture) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .hunterPage()
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(item: $selected) { capture in
            HunterCaptureDetail(archive: archive, id: capture.id)
        }
        .sheet(isPresented: $compare) {
            HunterComparisonScreen(archive: archive)
        }
        .sheet(item: $exported) { item in HunterExportSheet(item: item) }
        .alert("Export unavailable", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: { Text(message ?? "") }
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { message != nil }, set: { if !$0 { message = nil } })
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(HunterAppearance.cyan)
            TextField("Search observations", text: $query)
                .font(HunterAppearance.body())
                .accessibilityLabel("Search observations")
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .accessibilityLabel("Clear search")
            }
        }
        .padding(13).hunterGlass(radius: 13)
    }

    private var toolsRow: some View {
        HStack(spacing: 8) {
            Menu {
                Button("All sources") { source = nil }
                ForEach(archive.filterSources) { value in
                    Button { source = value } label: {
                        if source == value { Label(value.title, systemImage: "checkmark") }
                        else { Text(value.title) }
                    }
                }
            } label: {
                Label(source?.title ?? "All sources", systemImage: "line.3.horizontal.decrease")
                    .font(HunterAppearance.strong(14))
                    .padding(.horizontal, 10).frame(minHeight: 42)
                    .hunterGlass(radius: 13)
            }
            Spacer(minLength: 0)
            Button {
                compare = true
            } label: {
                Label("Compare", systemImage: "arrow.left.arrow.right")
                    .font(HunterAppearance.strong(14))
                    .padding(.horizontal, 10).frame(minHeight: 42)
                    .hunterGlass(radius: 13)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("journal-compare")
            if !results.isEmpty {
                HunterIconButton(icon: "square.and.arrow.up", title: "Export filtered observations") {
                    do { exported = HunterExportItem(url: try archive.export(results)) }
                    catch { message = "The CSV file could not be created." }
                }
            }
        }
    }
}

struct HunterCaptureRow: View {
    let capture: HunterCapture

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: capture.source.symbol)
                .foregroundStyle(HunterAppearance.cyan)
                .frame(width: 40, height: 40)
                .background(HunterAppearance.cyan.opacity(0.11), in: RoundedRectangle(cornerRadius: 11))
            VStack(alignment: .leading, spacing: 3) {
                Text(capture.title).font(HunterAppearance.strong(18)).lineLimit(2)
                Text("\(capture.subtitle) · \(HunterFormat.date(capture.createdAt))")
                    .font(HunterAppearance.body(14)).foregroundStyle(HunterAppearance.muted)
            }
            Spacer(minLength: 4)
            if capture.point != nil {
                Image(systemName: "mappin").font(.system(size: 13)).foregroundStyle(HunterAppearance.cyan)
            }
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(HunterAppearance.muted)
        }
        .padding(12)
        .hunterGlass(radius: 16)
        .accessibilityElement(children: .combine)
    }
}

struct HunterCaptureDetail: View {
    let archive: HunterArchive
    let id: UUID
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var removing = false
    @State private var exported: HunterExportItem?
    @State private var message: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let capture = archive.capture(id) {
                    contents(capture).hunterPage()
                }
            }
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "Observation") { dismiss() } }
            .sheet(isPresented: $editing) {
                if let capture = archive.capture(id) { HunterEditCapture(archive: archive, original: capture) }
            }
            .sheet(item: $exported) { item in HunterExportSheet(item: item) }
            .confirmationDialog("Delete this observation?", isPresented: $removing, titleVisibility: .visible) {
                Button("Delete Observation", role: .destructive, action: remove)
            }
            .alert("Couldn’t complete the action", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
    }

    private func contents(_ capture: HunterCapture) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HunterPageHeader(title: capture.title, subtitle: HunterFormat.date(capture.createdAt))
            HStack {
                HunterStatusTag(title: capture.source.title.uppercased(),
                                color: capture.source == .training ? HunterAppearance.warm : HunterAppearance.cyan)
                Spacer()
                Menu {
                    Button("Edit name and notes", systemImage: "pencil") { editing = true }
                    Button("Export CSV", systemImage: "square.and.arrow.up") { export(capture) }
                    Button("Delete observation", systemImage: "trash", role: .destructive) { removing = true }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.system(size: 26)).frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Observation actions")
            }
            metadata(capture)
            if let latest = capture.sweeps.last, let band = capture.band {
                VStack(alignment: .leading, spacing: 10) {
                    HunterSectionHeading(title: "Saved spectrum", detail: "dB RELATIVE")
                    HunterSpectrumCanvas(sweep: latest, band: band)
                }
                .padding(13).hunterGlass()
                VStack(alignment: .leading, spacing: 10) {
                    HunterSectionHeading(title: "Saved waterfall", detail: "\(capture.sweeps.count) SWEEPS")
                    HunterWaterfallCanvas(sweeps: capture.sweeps, band: band)
                }
                .padding(13).hunterGlass()
            }
            HunterSectionHeading(title: "Signals", detail: "\(capture.findings.count) DETECTED")
            if capture.findings.isEmpty {
                Text("No peaks met the detection threshold in this sweep.")
                    .font(HunterAppearance.body()).foregroundStyle(HunterAppearance.muted)
            }
            ForEach(capture.findings) { HunterFindingRow(finding: $0, source: capture.source) }
        }
    }

    private func metadata(_ capture: HunterCapture) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HunterKeyValue(name: "Band or source", value: capture.subtitle)
            if let point = capture.point { HunterKeyValue(name: "Location", value: point.label) }
            if let floor = capture.floor { HunterKeyValue(name: "Noise floor", value: HunterFormat.level(floor) + " dB rel.") }
            if !capture.notes.isEmpty {
                Divider()
                Text(capture.notes).font(HunterAppearance.body()).textSelection(.enabled)
            }
        }
        .padding(15).hunterGlass()
    }

    private func export(_ capture: HunterCapture) {
        do { exported = HunterExportItem(url: try archive.export([capture])) }
        catch { message = "The CSV file could not be created." }
    }

    private func remove() {
        do {
            try archive.remove(id)
            dismiss()
        } catch { message = "The journal entry could not be deleted." }
    }
}

struct HunterEditCapture: View {
    let archive: HunterArchive
    let original: HunterCapture
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var notes = ""
    @State private var error = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    HunterFormField(title: "Name", prompt: "Observation name", value: $title)
                    HunterFormField(title: "Notes", prompt: "Place, antenna, or conditions", value: $notes, multiLine: true)
                    Button("Save Changes", action: save).buttonStyle(HunterPrimaryStyle())
                }
                .hunterPage()
            }
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "Edit observation") { dismiss() } }
            .onAppear { title = original.title; notes = original.notes }
            .alert("Changes could not be saved", isPresented: $error) { Button("OK", role: .cancel) {} }
        }
    }

    private func save() {
        var edited = original
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.title = name.isEmpty ? original.title : String(name.prefix(80))
        edited.notes = String(notes.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1000))
        do {
            try archive.save(edited)
            dismiss()
        } catch { self.error = true }
    }
}

struct HunterExportSheet: View {
    let item: HunterExportItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 15) {
                HunterEmptyCard(symbol: "tablecells", title: "Observations CSV",
                                detail: "The CSV includes signal readings, notes, and any location saved with the observation.")
                ShareLink(item: item.url) {
                    Label("Share CSV File", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(HunterPrimaryStyle())
                Spacer()
            }
            .hunterPage()
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "Export observations") { dismiss() } }
        }
    }
}
