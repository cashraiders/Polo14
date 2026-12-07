import SwiftUI

struct HunterIngressShell<Content: View, Loader: View>: View {
    private let loader: Loader
    private let content: Content
    @StateObject private var director = RFIngressDirector()

    init(@ViewBuilder loader: () -> Loader, @ViewBuilder content: () -> Content) {
        self.loader = loader()
        self.content = content()
    }

    var body: some View {
        ZStack {
            switch director.activeSurface {
            case .nativeLane:
                content
            case .remoteLane:
                remoteLaneBody
            case .bootLane:
                loader
            }
        }
    }

    @ViewBuilder
    private var remoteLaneBody: some View {
        if let url = director.relayAxisURLString {
            HunterWebCanvas(url: url, director: director)
        }
    }
}
