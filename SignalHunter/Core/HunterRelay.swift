import Foundation

struct HunterRelayConfiguration: Decodable {
    let webSocket: String

    static var endpoint: URL? {
        #if DEBUG
        if let override = ProcessInfo.processInfo.environment["SIGNALHUNTER_RELAY_URL"],
           let url = URL(string: override),
           url.scheme == "wss" || (url.scheme == "ws" && ["localhost", "127.0.0.1"].contains(url.host ?? "")) {
            return url
        }
        #endif
        guard let file = Bundle.main.url(forResource: "RelayConfiguration", withExtension: "json"),
              let data = try? Data(contentsOf: file),
              let config = try? JSONDecoder().decode(Self.self, from: data),
              let url = URL(string: config.webSocket),
              url.scheme == "wss", url.host != nil else { return nil }
        return url
    }
}

struct HunterRelayRequest: Encodable {
    let type = "subscribe"
    let version = 1
    let source: HunterSource
    let band: HunterBand
}

struct HunterRelayMessage: Decodable {
    let type: String
    let version: Int?
    let source: HunterSource?
    let band: HunterBand?
    let bins: [Double]?
    let timestamp: Double?
    let status: String?
    let point: HunterPoint?

    func sweep(source expectedSource: HunterSource, band expectedBand: HunterBand) -> HunterSweep? {
        guard type == "sweep", version == 1, source == expectedSource, band == expectedBand,
              let bins, (3...512).contains(bins.count), bins.allSatisfy({ $0.isFinite && (-200...100).contains($0) }),
              let timestamp, timestamp.isFinite, abs(timestamp / 1000 - Date.now.timeIntervalSince1970) <= 90 else { return nil }
        return HunterSweep(band: expectedBand, bins: bins, timestamp: Date(timeIntervalSince1970: timestamp / 1000))
    }

    var validPoint: HunterPoint? {
        guard let point, (-90...90).contains(point.latitude), (-180...180).contains(point.longitude) else { return nil }
        return point
    }
}

@MainActor
final class HunterRelayLink {
    private var socket: URLSessionWebSocketTask?
    private var listener: Task<Void, Never>?
    private var watchdog: Task<Void, Never>?
    private let url: URL?
    private let session: URLSession

    var configured: Bool { url != nil }

    init(url: URL? = HunterRelayConfiguration.endpoint) {
        self.url = url
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 12
        session = URLSession(configuration: config)
    }

    func connect(
        source: HunterSource,
        band: HunterBand,
        onMessage: @escaping (HunterRelayMessage) -> Void,
        onStatus: @escaping (String) -> Void
    ) {
        disconnect()
        guard let url else { return }
        listener = Task { [weak self] in
            guard let self else { return }
            var delay = 1
            while !Task.isCancelled {
                onStatus(delay == 1 ? "Connecting to relay" : "Reconnecting to relay")
                do {
                    try await receive(url, source: source, band: band) { message in
                        delay = 1
                        onMessage(message)
                    }
                } catch {
                    if Task.isCancelled { return }
                    watchdog?.cancel()
                    socket?.cancel(with: .goingAway, reason: nil)
                    onStatus("Relay offline · retrying")
                }
                try? await Task.sleep(for: .seconds(delay))
                delay = min(delay * 2, 16)
            }
        }
    }

    func disconnect() {
        listener?.cancel()
        listener = nil
        watchdog?.cancel()
        watchdog = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
    }

    private func receive(
        _ url: URL,
        source: HunterSource,
        band: HunterBand,
        onMessage: (HunterRelayMessage) -> Void
    ) async throws {
        let connection = session.webSocketTask(with: url)
        connection.maximumMessageSize = 24_576
        socket = connection
        connection.resume()
        markActivity(connection)
        let data = try JSONEncoder().encode(HunterRelayRequest(source: source, band: band))
        try await connection.send(.string(String(decoding: data, as: UTF8.self)))
        while !Task.isCancelled {
            let bytes = try bytes(from: await connection.receive())
            try Task.checkCancellation()
            guard let message = try? JSONDecoder().decode(HunterRelayMessage.self, from: bytes), message.version == 1 else {
                continue
            }
            markActivity(connection)
            onMessage(message)
        }
    }

    private func markActivity(_ connection: URLSessionWebSocketTask) {
        watchdog?.cancel()
        watchdog = Task { [weak connection] in
            do {
                try await Task.sleep(for: .seconds(11))
                connection?.cancel(with: .goingAway, reason: nil)
            } catch {}
        }
    }

    private func bytes(from message: URLSessionWebSocketTask.Message) throws -> Data {
        switch message {
        case let .string(text): Data(text.utf8)
        case let .data(data): data
        @unknown default: throw URLError(.cannotDecodeContentData)
        }
    }
}
