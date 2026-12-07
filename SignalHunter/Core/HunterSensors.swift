import Foundation
import CoreBluetooth
import CoreLocation
import Observation

@MainActor
final class HunterBluetooth: NSObject, @preconcurrency CBCentralManagerDelegate {
    private var manager: CBCentralManager?
    private var requested = false
    var onFinding: ((HunterFinding) -> Void)?
    var onState: ((String) -> Void)?

    func start() {
        requested = true
        if let manager {
            centralManagerDidUpdateState(manager)
        } else {
            onState?("Waiting for Bluetooth")
            manager = CBCentralManager(delegate: self, queue: nil)
        }
    }

    func stop() {
        requested = false
        manager?.stopScan()
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard requested else { return }
        switch central.state {
        case .poweredOn:
            if !central.isScanning {
                central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
            }
            onState?("Listening for advertisements")
        case .unauthorized:
            onState?("Bluetooth permission is off")
        case .poweredOff:
            onState?("Turn on Bluetooth to scan")
        case .unsupported:
            onState?("Bluetooth scan unavailable")
        case .unknown, .resetting:
            onState?("Waiting for Bluetooth")
        @unknown default:
            onState?("Bluetooth scan unavailable")
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let level = RSSI.doubleValue
        guard requested, (-127...0).contains(level) else { return }
        let broadcast = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = (broadcast ?? peripheral.name)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let shortID = String(peripheral.identifier.uuidString.prefix(5))
        onFinding?(HunterFinding(
            id: peripheral.identifier.uuidString,
            title: name.flatMap { $0.isEmpty ? nil : String($0.prefix(64)) } ?? "Bluetooth device \(shortID)",
            frequency: nil,
            level: level,
            family: .bluetooth,
            timestamp: .now
        ))
    }
}

@MainActor
@Observable
final class HunterLocator: NSObject, @preconcurrency CLLocationManagerDelegate {
    private var manager: CLLocationManager?
    private(set) var point: HunterPoint?
    private(set) var status = "Location sharing is off"
    private var pending = false

    func request() {
        let locator = manager ?? CLLocationManager()
        locator.delegate = self
        locator.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager = locator
        pending = true
        point = nil
        locationManagerDidChangeAuthorization(locator)
    }

    func clear() {
        pending = false
        point = nil
        status = "Location sharing is off"
        manager?.stopUpdatingLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard pending else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            status = "Awaiting location permission"
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            status = "Finding your location"
            manager.requestLocation()
        case .denied, .restricted:
            status = "Location permission is off"
            pending = false
        @unknown default:
            status = "Location is unavailable"
            pending = false
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard pending else { return }
        pending = false
        guard let location = locations.last,
              location.horizontalAccuracy >= 0,
              abs(location.timestamp.timeIntervalSinceNow) < 120,
              CLLocationCoordinate2DIsValid(location.coordinate) else {
            status = "No recent location fix"
            return
        }
        point = HunterPoint(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
        status = location.horizontalAccuracy <= 100 ? "Location ready" : "Approximate location ready"
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        guard pending else { return }
        pending = false
        status = "No location fix. Try again."
    }
}
