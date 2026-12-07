import SwiftUI

enum HunterStationTab: String, CaseIterable, Identifiable {
    case scan, journal, map, guide, settings
    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var symbol: String {
        switch self {
        case .scan: "waveform.path"
        case .journal: "list.bullet.rectangle.portrait"
        case .map: "map"
        case .guide: "book"
        case .settings: "gearshape"
        }
    }
}

struct HunterRootScreen: View {
    @AppStorage("hunter.onboarding.finished") private var completed = false
    @AppStorage("hunter.sensitivity") private var savedSensitivity = 12.0
    @Environment(\.scenePhase) private var scenePhase
    @State private var workspace = HunterWorkspace()
    @State private var tab = HunterStationTab.scan

    var body: some View {
        ZStack {
            HunterAtmosphere()
            if !completed {
                HunterWelcome {
                    withAnimation(.easeInOut(duration: 0.22)) { completed = true }
                }
                .transition(.opacity)
            } else {
                workstation
                    .transition(.opacity)
            }
        }
        .foregroundStyle(HunterAppearance.ink)
        .task {
            workspace.sensitivity = min(max(savedSensitivity, 6), 30)
        }
        .onChange(of: workspace.sensitivity) { _, value in savedSensitivity = value }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { workspace.stop() }
        }
    }

    private var workstation: some View {
        VStack(spacing: 0) {
            Group {
                switch tab {
                case .scan:
                    HunterScanner(workspace: workspace) { tab = .settings }
                case .journal:
                    HunterJournal(archive: workspace.archive) { tab = .scan }
                case .map:
                    HunterAtlas(archive: workspace.archive) { tab = .journal }
                case .guide:
                    HunterGuide { band in
                        if workspace.source == .bluetooth { workspace.selectSource(.training) }
                        workspace.selectBand(band)
                        tab = .scan
                    }
                case .settings:
                    HunterSettings(workspace: workspace) {
                        workspace.stop()
                        tab = .scan
                        completed = false
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            tabBar
        }
    }

    private var tabBar: some View {
        HStack(spacing: 3) {
            ForEach(HunterStationTab.allCases) { item in
                Button {
                    tab = item
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 18, weight: tab == item ? .semibold : .regular))
                            .frame(height: 21)
                        Text(item.title).font(HunterAppearance.strong(12)).lineLimit(1)
                    }
                    .foregroundStyle(tab == item ? HunterAppearance.cyan : HunterAppearance.muted)
                    .frame(maxWidth: .infinity, minHeight: 53)
                    .background {
                        if tab == item {
                            RoundedRectangle(cornerRadius: 13).fill(HunterAppearance.cyan.opacity(0.105))
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == item ? .isSelected : [])
                .accessibilityIdentifier("tab-\(item.rawValue)")
            }
        }
        .padding(6)
        .hunterGlass(radius: 20)
        .padding(.horizontal, 15)
        .padding(.top, 5)
        .padding(.bottom, 4)
        .background(HunterAppearance.background.opacity(0.93).ignoresSafeArea(edges: .bottom))
    }
}

struct HunterSplash: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var orbit = false

    var body: some View {
        VStack(spacing: 19) {
            HunterRadarMark(symbol: "waveform", sweeping: orbit && !reduceMotion)
                .frame(width: 114, height: 114)
            Text("SignalHunter").font(HunterAppearance.display(43))
            ProgressView()
                .tint(HunterAppearance.cyan)
                .accessibilityLabel("Loading SignalHunter")
        }
        .task { orbit = true }
    }
}

struct HunterRadarMark: View {
    let symbol: String
    var sweeping = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            let diameter = min(geometry.size.width, geometry.size.height)
            ZStack {
                Circle().fill(HunterAppearance.cyan.opacity(0.045))
                ForEach([0.33, 0.56, 0.78, 0.99], id: \.self) { fraction in
                    Circle().strokeBorder(HunterAppearance.cyan.opacity(0.17))
                        .frame(width: diameter * fraction, height: diameter * fraction)
                }
                Circle()
                    .trim(from: 0.04, to: 0.19)
                    .stroke(HunterAppearance.cyan, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .frame(width: diameter * 0.98, height: diameter * 0.98)
                    .shadow(color: HunterAppearance.cyan.opacity(0.48), radius: 8)
                    .rotationEffect(.degrees(sweeping && !reduceMotion ? 360 : 0))
                    .animation(sweeping && !reduceMotion ? .linear(duration: 1.35).repeatForever(autoreverses: false) : nil, value: sweeping)
                Image(systemName: symbol)
                    .font(.system(size: diameter * 0.29, weight: .light))
                    .foregroundStyle(HunterAppearance.cyan)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .accessibilityHidden(true)
    }
}

struct HunterWelcome: View {
    let finish: () -> Void
    @State private var page = 0

    private let steps = [
        HunterWelcomeStep(symbol: "waveform", title: "See the spectrum", detail: "Explore changing radio activity with a live spectrum and a scrolling view of power over time."),
        HunterWelcomeStep(symbol: "antenna.radiowaves.left.and.right", title: "Pick a source", detail: "Practice with a simulation, discover nearby Bluetooth LE devices, or stream from a connected RTL-SDR station."),
        HunterWelcomeStep(symbol: "map", title: "Build a field journal", detail: "Save signals and compare surveys over time. Location is optional and stays with the observations on this iPhone.")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                HStack {
                    Label("SignalHunter", systemImage: "waveform.path")
                        .font(HunterAppearance.strong(19))
                    Spacer()
                    Button("Skip", action: finish).font(HunterAppearance.strong(16))
                }
                HunterRadarMark(symbol: steps[page].symbol)
                    .frame(width: 216, height: 216)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .hunterGlass(highlighted: true)
                VStack(alignment: .leading, spacing: 11) {
                    Text(steps[page].title)
                        .font(HunterAppearance.display(45))
                        .accessibilityAddTraits(.isHeader)
                    Text(steps[page].detail)
                        .font(HunterAppearance.body(20))
                        .foregroundStyle(HunterAppearance.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 7) {
                    ForEach(steps.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? HunterAppearance.cyan : HunterAppearance.line)
                            .frame(width: index == page ? 22 : 8, height: 6)
                    }
                    Spacer()
                }
                .accessibilityLabel("Step \(page + 1) of \(steps.count)")
                Button(page == steps.count - 1 ? "Open Scanner" : "Continue", action: advance)
                    .buttonStyle(HunterPrimaryStyle())
                if page > 0 {
                    Button("Back") { withAnimation(.easeInOut(duration: 0.2)) { page -= 1 } }
                        .font(HunterAppearance.strong(17))
                }
            }
            .hunterPage()
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func advance() {
        if page == steps.count - 1 { finish() }
        else { withAnimation(.easeInOut(duration: 0.2)) { page += 1 } }
    }
}

struct HunterWelcomeStep {
    let symbol: String
    let title: String
    let detail: String
}
