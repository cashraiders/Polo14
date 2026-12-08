import Foundation
import Observation

@MainActor
@Observable
final class HunterWorkspace {
    let archive = HunterArchive()
    let locator = HunterLocator()
    private let bluetooth = HunterBluetooth()
    private let relay = HunterRelayLink()
    private var run: Task<Void, Never>?
    private var lastRemote: Date?
    private var receiverPoint: HunterPoint?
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
    var relayConfigured: Bool { relay.configured }
    var canSave: Bool { !findings.isEmpty || latest != nil }

    init() {
        bluetooth.onState = { [weak self] message in self?.status = message }
        bluetooth.onFinding = { [weak self] finding in self?.record(finding) }
    }

    func selectSource(_ value: HunterSource) {
        guard value != source else { return }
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
        guard source != .receiver || relay.configured else { return }
        startedAt = .now
        if source == .bluetooth {
            bluetooth.start()
        } else {
            relay.connect(source: source, band: band) { [weak self] message in
                self?.receive(message)
            } onStatus: { [weak self] message in
                self?.relayStatus(message)
            }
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
        relay.disconnect()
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
        lastRemote = nil
        receiverPoint = nil
        status = idleStatus()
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
            point: source == .receiver ? receiverPoint : nil,
            findings: findings,
            sweeps: Array(sweeps.suffix(24)),
            floor: noiseFloor
        )
    }

    private func idleStatus() -> String {
        switch source {
        case .training: "On-device simulation"
        case .bluetooth: "Ready to scan nearby devices"
        case .receiver: relay.configured ? "Ready to contact relay" : "Receiver service unavailable"
        }
    }

    private func tick() {
        guard let startedAt else { return }
        elapsed = Date.now.timeIntervalSince(startedAt)
        switch source {
        case .training:
            if lastRemote.map({ Date.now.timeIntervalSince($0) < 2.5 }) != true {
                status = relay.configured ? "Offline simulation" : "On-device simulation"
                append(HunterAnalysis.training(band, step: step))
            }
            step += 1
        case .bluetooth:
            let now = Date.now
            devices = devices.filter { now.timeIntervalSince($0.value.timestamp) <= 35 }
            findings = devices.values.sorted { $0.level > $1.level }
        case .receiver:
            break
        }
    }

    private func relayStatus(_ message: String) {
        if source == .receiver { status = message }
    }

    private func receive(_ message: HunterRelayMessage) {
        guard running else { return }
        if let sweep = message.sweep(source: source, band: band) {
            lastRemote = .now
            if source == .receiver { receiverPoint = message.validPoint }
            status = source == .training ? "Relay simulation" : "Receiver streaming"
            append(sweep)
        } else if source == .receiver, message.source == source, message.band == band,
                  message.type == "status", let state = message.status {
            switch state {
            case "awaiting_receiver": status = "Waiting for station power data"
            case "receiver_connected": status = "Receiver streaming"
            case "sweep_failed": status = "Station could not read this band · retrying"
            case "receiver_offline": status = "Station offline"
            default: break
            }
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
