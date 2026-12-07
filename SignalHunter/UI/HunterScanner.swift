import SwiftUI

struct HunterScanner: View {
    let workspace: HunterWorkspace
    let openSettings: () -> Void
    @State private var chartMode = HunterChartMode.spectrum
    @State private var cursor: Double?
    @State private var sourcePicker = false
    @State private var draft: HunterCapture?
    @State private var saved = false
    @State private var saveFeedback: Task<Void, Never>?
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeading
                sourceControl
                if workspace.source == .bluetooth {
                    bluetoothPanel
                } else {
                    spectrumPanel
                }
                metrics
                actions
                detections
            }
            .hunterPage()
        }
        .scrollBounceBehavior(.basedOnSize)
        .sheet(isPresented: $sourcePicker) {
            HunterSourcePicker(workspace: workspace)
        }
        .sheet(item: $draft) { capture in
            HunterSaveSheet(workspace: workspace, draft: capture) { showSaved() }
        }
        .sheet(item: Bindable(workspace).selectedFinding) {
            HunterFindingSheet(finding: $0, source: workspace.source)
        }
        .onChange(of: workspace.band) { _, _ in cursor = nil }
        .onChange(of: workspace.source) { _, _ in cursor = nil }
        .onChange(of: workspace.startedAt) { _, value in
            if value != nil { cursor = nil }
        }
    }

    private var pageHeading: some View {
        HStack(alignment: .top) {
            HunterPageHeader(title: "Scanner", subtitle: "Explore radio activity around you.")
            HunterIconButton(icon: "slider.horizontal.3", title: "Scanner settings", action: openSettings)
                .padding(.top, 8)
        }
    }

    private var sourceControl: some View {
        Button {
            sourcePicker = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: workspace.source.symbol)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(HunterAppearance.cyan)
                    .frame(width: 39, height: 39)
                    .background(HunterAppearance.cyan.opacity(0.11), in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 2) {
                    Text(workspace.source.title)
                        .font(HunterAppearance.strong(18))
                        .foregroundStyle(HunterAppearance.ink)
                    Text(workspace.status)
                        .font(HunterAppearance.body(13))
                        .foregroundStyle(HunterAppearance.muted)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(HunterAppearance.cyan)
            }
            .padding(10)
            .hunterGlass(radius: 17)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("scan-source")
        .accessibilityHint("Change measurement source")
    }

    private var spectrumPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                bandPicker
                Spacer(minLength: 6)
                HunterStatusTag(
                    title: workspace.source == .training ? "SIMULATION" : (workspace.running ? "RECEIVER" : "STANDBY"),
                    color: workspace.source == .training ? HunterAppearance.warm : HunterAppearance.cyan
                )
            }
            modeControl
            ZStack {
                switch chartMode {
                case .spectrum:
                    HunterSpectrumCanvas(
                        sweep: workspace.latest,
                        band: workspace.band,
                        held: workspace.holdPeak ? workspace.peakHold : [],
                        selectedFrequency: cursor,
                        inspect: { cursor = $0 }
                    )
                case .waterfall:
                    HunterWaterfallCanvas(sweeps: workspace.sweeps, band: workspace.band)
                }
                if workspace.latest == nil {
                    Text(workspace.running ? "Waiting for power data" : "Start a scan to see activity")
                        .font(HunterAppearance.strong(14))
                        .foregroundStyle(HunterAppearance.muted)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(HunterAppearance.background.opacity(0.91), in: Capsule())
                        .allowsHitTesting(false)
                }
            }
            panelFooter
        }
        .padding(15)
        .hunterGlass(highlighted: true)
    }

    private var bandPicker: some View {
        Menu {
            ForEach(HunterBand.allCases) { band in
                Button {
                    workspace.selectBand(band)
                } label: {
                    if workspace.band == band { Label(band.title, systemImage: "checkmark") }
                    else { Text(band.title) }
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(workspace.band.title).font(HunterAppearance.strong(22))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold)).foregroundStyle(HunterAppearance.cyan)
                }
                Text(workspace.band.label)
                    .font(HunterAppearance.mono(10)).foregroundStyle(HunterAppearance.muted)
            }
            .foregroundStyle(HunterAppearance.ink)
        }
        .accessibilityIdentifier("scan-band")
        .accessibilityHint("Choose a frequency band")
    }

    private var modeControl: some View {
        HStack(spacing: 2) {
            ForEach(HunterChartMode.allCases) { mode in
                Button {
                    chartMode = mode
                } label: {
                    Text(mode.rawValue)
                        .font(HunterAppearance.strong(14))
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .foregroundStyle(chartMode == mode ? HunterAppearance.cyan : HunterAppearance.muted)
                        .background {
                            if chartMode == mode {
                                RoundedRectangle(cornerRadius: 8).fill(HunterAppearance.cyan.opacity(0.14))
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chartMode == mode ? .isSelected : [])
            }
        }
        .padding(3)
        .background(HunterAppearance.background.opacity(0.77), in: RoundedRectangle(cornerRadius: 11))
    }

    private var panelFooter: some View {
        HStack(spacing: 6) {
            if let cursor, let sweep = workspace.latest, chartMode == .spectrum {
                let index = binIndex(at: cursor, in: sweep)
                let measured = sweep.band.frequency(at: index, count: sweep.bins.count)
                Text("\(HunterFormat.frequency(measured)) MHz · \(HunterFormat.level(sweep.bins[index])) dB rel.")
                    .font(HunterAppearance.mono(9))
                    .foregroundStyle(HunterAppearance.cyan)
                Button {
                    self.cursor = nil
                } label: {
                    Image(systemName: "xmark.circle.fill").padding(4)
                }
                .accessibilityLabel("Clear spectrum cursor")
            } else {
                Text(chartMode == .spectrum ? "RELATIVE POWER" : "LOW TO HIGH POWER")
                    .font(HunterAppearance.mono(9))
                    .foregroundStyle(HunterAppearance.muted)
            }
            Spacer(minLength: 4)
            if chartMode == .spectrum {
                Button {
                    workspace.holdPeak.toggle()
                } label: {
                    Label("Peak hold", systemImage: workspace.holdPeak ? "checkmark.circle.fill" : "circle")
                        .font(HunterAppearance.strong(13))
                        .foregroundStyle(workspace.holdPeak ? HunterAppearance.warm : HunterAppearance.muted)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(workspace.holdPeak ? .isSelected : [])
            } else {
                Capsule()
                    .fill(LinearGradient(colors: [HunterAppearance.background, HunterAppearance.cyan, .white],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: 65, height: 5)
            }
        }
        .frame(minHeight: 24)
    }

    private var bluetoothPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nearby devices").font(HunterAppearance.strong(24))
                    Text("Bluetooth LE advertisements")
                        .font(HunterAppearance.body(15)).foregroundStyle(HunterAppearance.muted)
                }
                Spacer()
                HunterRadarMark(symbol: "dot.radiowaves.left.and.right", sweeping: workspace.running)
                    .frame(width: 65, height: 65)
            }
            Text("iPhone reports advertisement strength, without a per-channel RF spectrum.")
                .font(HunterAppearance.body()).foregroundStyle(HunterAppearance.muted)
            if workspace.status == "Bluetooth permission is off", let url = URL(string: UIApplication.openSettingsURLString) {
                Button("Open iOS Settings") { openURL(url) }
                    .buttonStyle(HunterPrimaryStyle(filled: false))
            }
        }
        .padding(16)
        .hunterGlass(highlighted: true)
    }

    private var metrics: some View {
        HStack(spacing: 8) {
            metric("SIGNALS", value: "\(workspace.findings.count)")
            metric(workspace.source == .bluetooth ? "BEST RSSI" : "FLOOR", value:
                (workspace.source == .bluetooth ? workspace.findings.first?.level : workspace.noiseFloor)
                    .map(HunterFormat.level) ?? "—"
            )
            metric("ELAPSED", value: HunterFormat.elapsed(workspace.elapsed))
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            if workspace.source == .receiver && !workspace.relayConfigured {
                Button("Try Training") {
                    workspace.selectSource(.training)
                    workspace.start()
                }
                .buttonStyle(HunterPrimaryStyle())
            } else {
                Button {
                    workspace.toggleRunning()
                } label: {
                    Label(workspace.running ? "Stop Scan" : "Start Scan",
                          systemImage: workspace.running ? "stop.fill" : "play.fill")
                }
                .buttonStyle(HunterPrimaryStyle())
                .accessibilityIdentifier("scan-run")
            }
            if workspace.canSave {
                Button {
                    draft = workspace.makeCapture()
                } label: {
                    Label(saved ? "Saved" : "Save", systemImage: saved ? "checkmark" : "bookmark")
                }
                .buttonStyle(HunterPrimaryStyle(filled: false))
                .accessibilityIdentifier("scan-save")
            }
        }
    }

    private var detections: some View {
        VStack(alignment: .leading, spacing: 9) {
            HunterSectionHeading(
                title: workspace.source == .bluetooth ? "Devices" : "Detected peaks",
                detail: workspace.source == .bluetooth ? "BY RSSI" : "BY POWER"
            )
            if workspace.findings.isEmpty {
                Text("Signals appear here as they are detected.")
                    .font(HunterAppearance.body(15)).foregroundStyle(HunterAppearance.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(13).hunterGlass(radius: 14)
            } else {
                LazyVStack(spacing: 7) {
                    ForEach(workspace.findings) { finding in
                        Button {
                            workspace.selectedFinding = finding
                        } label: {
                            HunterFindingRow(finding: finding, source: workspace.source)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func binIndex(at frequency: Double, in sweep: HunterSweep) -> Int {
        let band = sweep.band.range
        let fraction = (frequency - band.lowerBound) / (band.upperBound - band.lowerBound)
        return min(max(Int((fraction * Double(sweep.bins.count - 1)).rounded()), 0), sweep.bins.count - 1)
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(HunterAppearance.mono(20)).foregroundStyle(HunterAppearance.ink).lineLimit(1)
            Text(title).font(HunterAppearance.mono(9)).foregroundStyle(HunterAppearance.muted).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 9)
        .padding(.horizontal, 10)
        .hunterGlass(radius: 13)
        .accessibilityElement(children: .combine)
    }

    private func showSaved() {
        saveFeedback?.cancel()
        saved = true
        saveFeedback = Task {
            do {
                try await Task.sleep(for: .seconds(2))
                saved = false
            } catch {}
        }
    }
}

struct HunterSourcePicker: View {
    let workspace: HunterWorkspace
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 11) {
                    ForEach(HunterSource.allCases) { source in
                        Button {
                            workspace.selectSource(source)
                            dismiss()
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: source.symbol)
                                    .font(.system(size: 19))
                                    .frame(width: 35, height: 35)
                                    .foregroundStyle(HunterAppearance.cyan)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(source.title).font(HunterAppearance.strong(20))
                                    Text(description(for: source))
                                        .font(HunterAppearance.body(16)).foregroundStyle(HunterAppearance.muted)
                                }
                                Spacer()
                                if source == workspace.source {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(HunterAppearance.cyan)
                                }
                            }
                            .padding(12)
                            .hunterGlass(highlighted: source == workspace.source)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .hunterPage()
            }
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "Measurement source") { dismiss() } }
        }
    }

    private func description(for source: HunterSource) -> String {
        if source == .receiver && !workspace.relayConfigured {
            return "No relay is connected for this build."
        }
        return source.explanation
    }
}

struct HunterSaveSheet: View {
    let workspace: HunterWorkspace
    let draft: HunterCapture
    let saved: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var title = ""
    @State private var notes = ""
    @State private var includeLocation = false
    @State private var error: String?

    private var captureLocation: HunterPoint? {
        draft.source == .receiver ? draft.point : workspace.locator.point
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HunterPageHeader(title: "Save observation", subtitle: "Add this measurement to your field journal.")
                    HunterFormField(title: "Name", prompt: "Use the default name", value: $title)
                    HunterFormField(title: "Notes", prompt: "Place, antenna, or conditions", value: $notes, multiLine: true)
                    if draft.source != .training { locationPanel }
                    Button(includeLocation && captureLocation == nil ? "Save Without Location" : "Save to Journal", action: save)
                        .buttonStyle(HunterPrimaryStyle())
                        .accessibilityIdentifier("save-confirm")
                }
                .hunterPage()
            }
            .scrollDismissesKeyboard(.interactively)
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "New observation") { dismiss() } }
            .alert("Couldn’t save observation", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(error ?? "")
            }
        }
        .onDisappear { workspace.locator.clear() }
    }

    private var locationPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(draft.source == .receiver ? "Include station location" : "Include my location", isOn: $includeLocation)
                .font(HunterAppearance.strong(17))
                .onChange(of: includeLocation) { _, value in
                    guard draft.source == .bluetooth else { return }
                    if value { workspace.locator.request() } else { workspace.locator.clear() }
                }
            if includeLocation {
                Text(captureLocation?.label ??
                     (draft.source == .receiver ? "The receiver did not share a position." : workspace.locator.status))
                    .font(HunterAppearance.body(15)).foregroundStyle(HunterAppearance.muted)
                if draft.source == .bluetooth && captureLocation == nil {
                    if workspace.locator.status == "Location permission is off",
                       let url = URL(string: UIApplication.openSettingsURLString) {
                        Button("Open iOS Settings") { openURL(url) }.font(HunterAppearance.strong(15))
                    } else {
                        Button("Retry location") { workspace.locator.request() }.font(HunterAppearance.strong(15))
                    }
                }
            }
        }
        .padding(14)
        .hunterGlass()
    }

    private func save() {
        var capture = draft
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { capture.title = String(name.prefix(80)) }
        capture.notes = String(notes.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1000))
        capture.point = includeLocation ? captureLocation : nil
        do {
            try workspace.archive.save(capture)
            saved()
            dismiss()
        } catch {
            self.error = "Check the available storage and try again."
        }
    }
}
