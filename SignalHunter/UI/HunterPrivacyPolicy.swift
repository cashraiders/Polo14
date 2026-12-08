import SwiftUI
import WebKit

struct HunterPrivacyPolicy: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let file = Bundle.main.url(forResource: "PrivacyPolicy", withExtension: "html") {
                    PrivacyDocument(file: file)
                } else {
                    Link("Open the published privacy policy", destination: HunterRemoteGlyphs.privacyPolicyURL)
                }
            }
            .toolbar { HunterSheetHeader(title: "Privacy Policy") { dismiss() } }
        }
    }
}

private struct PrivacyDocument: UIViewRepresentable {
    let file: URL
    @Environment(\.openURL) private var openURL

    func makeCoordinator() -> Coordinator { Coordinator(openURL: openURL) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.loadFileURL(file, allowingReadAccessTo: file)
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let openURL: OpenURLAction

        init(openURL: OpenURLAction) { self.openURL = openURL }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let url = action.request.url, url.isFileURL {
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
            if action.navigationType == .linkActivated, let url = action.request.url,
               url.scheme == "https" || url.scheme == "mailto" {
                openURL(url)
            }
        }
    }
}
