import Foundation
import Observation

@MainActor
@Observable
final class HunterWorkspace {
    let archive = HunterArchive()
    let locator = HunterLocator()
    private let bluetooth = HunterBluetooth()
    private var run: Task<Void, Never>?
    private var devices: [String: HunterFinding] = [:]
    private var step = 0

    private(set) var source: HunterSource = .training
    private(set) var band: HunterBand = .broadcast
    private(set) var sweeps: [HunterSweep] = []
    private(set) var findings: [HunterFinding] = []
    private(set) var status = "On-device simulation"
    private(set) var startedAt: Date?
    private(set) var elapsed: Double = 0
    var selectedFinding: HunterFinding?
    var holdPeak = false
    private(set) var peakHold: [Double] = []
    var sensitivity = 12.0 {
        didSet { refreshPeaks() }
    }

    var running: Bool { startedAt != nil }
    var latest: HunterSweep? { sweeps.last }
    var noiseFloor: Double? { HunterAnalysis.floor(latest) }
    var canSave: Bool { !findings.isEmpty || latest != nil }

    init() {
        bluetooth.onState = { [weak self] message in self?.status = message }
        bluetooth.onFinding = { [weak self] finding in self?.record(finding) }
    }

    func selectSource(_ value: HunterSource) {
        guard HunterSource.scanSources.contains(value), value != source else { return }
        stop()
        source = value
        reset()
    }

    func selectBand(_ value: HunterBand) {
        guard value != band else { return }
        let resume = running
        stop()
        band = value
        reset()
        if resume { start() }
    }

    func toggleRunning() {
        if running { stop() } else { start() }
    }

    func start() {
        guard !running else { return }
        reset()
        startedAt = .now
        if source == .bluetooth {
            bluetooth.start()
        }
        tick()
        run = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(400))
                if Task.isCancelled { return }
                self?.tick()
            }
        }
    }

    func stop() {
        run?.cancel()
        run = nil
        bluetooth.stop()
        if running { status = "Scan stopped" }
        startedAt = nil
    }

    func reset() {
        sweeps = []
        findings = []
        devices = [:]
        peakHold = []
        selectedFinding = nil
        elapsed = 0
        step = 0
        status = source == .training ? "On-device simulation" : "Ready to scan nearby devices"
    }

    func makeCapture() -> HunterCapture? {
        guard canSave else { return nil }
        let defaultTitle = source == .bluetooth ? "Bluetooth survey" : "\(band.title) observation"
        return HunterCapture(
            createdAt: .now,
            source: source,
            band: source == .bluetooth ? nil : band,
            title: defaultTitle,
            notes: "",
            point: nil,
            findings: findings,
            sweeps: Array(sweeps.suffix(24)),
            floor: noiseFloor
        )
    }

    private func tick() {
        guard let startedAt else { return }
        elapsed = Date.now.timeIntervalSince(startedAt)
        if source == .training {
            append(HunterAnalysis.training(band, step: step))
            step += 1
        } else {
            let now = Date.now
            devices = devices.filter { now.timeIntervalSince($0.value.timestamp) <= 35 }
            findings = devices.values.sorted { $0.level > $1.level }
        }
    }

    private func append(_ sweep: HunterSweep) {
        if sweeps.last?.bins.count != sweep.bins.count {
            sweeps = []
            peakHold = []
        }
        sweeps.append(sweep)
        if sweeps.count > 42 { sweeps.removeFirst(sweeps.count - 42) }
        peakHold = peakHold.isEmpty ? sweep.bins : zip(peakHold, sweep.bins).map { max($0.0, $0.1) }
        refreshPeaks()
    }

    private func refreshPeaks() {
        if let latest { findings = HunterAnalysis.peaks(in: latest, margin: sensitivity) }
    }

    private func record(_ finding: HunterFinding) {
        guard running, source == .bluetooth else { return }
        if devices.count >= 150, devices[finding.id] == nil,
           let oldest = devices.min(by: { $0.value.timestamp < $1.value.timestamp })?.key {
            devices.removeValue(forKey: oldest)
        }
        devices[finding.id] = finding
        findings = devices.values.sorted { $0.level > $1.level }
    }
}
