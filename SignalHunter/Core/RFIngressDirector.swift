import SwiftUI
import Network
import Foundation
import Combine

@MainActor
final class RFIngressDirector: ObservableObject {
    @Published var activeSurface: RFSurfacePhase = .bootLane
    @Published var relayAxisURLString: String?

    private let pathMonitor = NWPathMonitor()
    private let pathQueue = DispatchQueue(label: "RFIngressDirectorNetworkPathQueue")
    private var didResolveRemote = false

    init() {
        observeRemoteFlowNetworkPath()
        beginRemoteFlowSurfaceResolution()
    }

    private func beginRemoteFlowSurfaceResolution() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self else { return }
            if !self.didResolveRemote {
                self.activeSurface = .nativeLane
            }
        }
        Task { await resolveRemoteFlowSurface() }
    }

    private func resolveRemoteFlowSurface() async {
        if let url = await fetchConfiguredRemoteBrowseURL() {
            didResolveRemote = true
            relayAxisURLString = url.absoluteString
            activeSurface = .remoteLane
        } else {
            activeSurface = .nativeLane
        }
        HunterSessionLatch.shared.isFirstLaunch = false
    }

    private func observeRemoteFlowNetworkPath() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            guard path.status == .unsatisfied else { return }
            DispatchQueue.main.async {
                self?.activeSurface = .nativeLane
            }
        }
        pathMonitor.start(queue: pathQueue)
    }

    func fetchConfiguredRemoteBrowseURL() async -> URL? {
        do {
            let assembled = HunterRemoteGlyphs.assembledRemoteManifest()
            guard let configUrl = URL(string: assembled) else {
                fallbackRemoteFlowToContentSurface()
                return nil
            }

            var request = URLRequest(url: configUrl)
            request.timeoutInterval = TimeInterval.random(in: 9...12)

            let (data, _) = try await URLSession.shared.data(for: request)

            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: String],
                  let urlString = json["url"],
                  let url = URL(string: urlString) else {
                fallbackRemoteFlowToContentSurface()
                return nil
            }

            let tempRequest = URLRequest(url: url)
            let (_, response) = try await URLSession.shared.data(for: tempRequest)
            if let finalURL = response.url,
               finalURL.absoluteString == HunterRemoteGlyphs.privacyPolicyURL.absoluteString {
                fallbackRemoteFlowToContentSurface()
                return nil
            }

            return url
        } catch {
            fallbackRemoteFlowToContentSurface()
            return nil
        }
    }

    private func fallbackRemoteFlowToContentSurface() {
        activeSurface = .nativeLane
    }

    deinit {
        pathMonitor.cancel()
    }
}
