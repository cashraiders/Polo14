import SwiftUI
@preconcurrency import WebKit

struct HunterWebCanvas: UIViewRepresentable {
    let url: String
    let director: RFIngressDirector
    private let frameAgentToken = hunterMakeInlineFrameUserAgentString()

    func makeUIView(context: Context) -> WKWebView {
        let frameView = WKWebView(
            frame: .zero,
            configuration: buildInlineFrameKitConfiguration()
        )
        applyInlineFrame(frameView, coordinator: context.coordinator)
        loadInlineFrameRequestIfValid(frameView)

        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(
            context.coordinator,
            action: #selector(HunterWebCanvasPilot.performInlineFramePullToRefresh(_:)),
            for: .valueChanged
        )
        refreshControl.tintColor = .black
        frameView.scrollView.refreshControl = refreshControl

        return frameView
    }

    func updateUIView(_ frameView: WKWebView, context: Context) {}

    func makeCoordinator() -> HunterWebCanvasPilot {
        HunterWebCanvasPilot(self)
    }

    func reloadInlineFramePage(_ frameView: WKWebView) {
        frameView.reload()
    }

    private func buildInlineFrameKitConfiguration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences = prefs
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsAirPlayForMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        return configuration
    }

    private func applyInlineFrame(_ frameView: WKWebView, coordinator: HunterWebCanvasPilot) {
        frameView.navigationDelegate = coordinator
        frameView.customUserAgent = frameAgentToken
        frameView.allowsBackForwardNavigationGestures = true
        frameView.scrollView.showsHorizontalScrollIndicator = false
    }

    private func loadInlineFrameRequestIfValid(_ frameView: WKWebView) {
        guard let url = URL(string: url) else { return }
        frameView.load(URLRequest(url: url))
    }
}

final class HunterWebCanvasPilot: NSObject, WKNavigationDelegate {
    let inlineFrame: HunterWebCanvas

    init(_ container: HunterWebCanvas) {
        self.inlineFrame = container
    }

    @objc func performInlineFramePullToRefresh(_ sender: UIRefreshControl) {
        if let frameView = sender.hunterFirstSuperview(matching: WKWebView.self) {
            inlineFrame.reloadInlineFramePage(frameView)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            sender.endRefreshing()
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if navigationAction.request.url != nil {
            HunterSessionLatch.shared.text = inlineFrame.url
        }
        decisionHandler(inlineFrameNavigationPolicy(navigationAction))
    }

    private func inlineFrameNavigationPolicy(_ navigationAction: WKNavigationAction) -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url, let scheme = url.scheme else {
            return .allow
        }

        let externalSchemes = ["tel", "mailto", "tg", "phonepe", "paytmmp"]
        if externalSchemes.contains(scheme) {
            UIApplication.shared.open(url)
            return .cancel
        }
        return .allow
    }
}

private func hunterMakeInlineFrameUserAgentString() -> String {
    let device = UIDevice.current
    let osVersion = device.systemVersion.replacingOccurrences(of: ".", with: "_")

    return """
    Mozilla/5.0 (\(device.model); CPU \(device.model) OS \(osVersion) like Mac OS X) \
    AppleWebKit/605.1.15 (KHTML, like Gecko) Version/\(device.systemVersion) Mobile/15E148 Safari/604.1
    """
}
