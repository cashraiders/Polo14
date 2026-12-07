import SwiftUI
import StoreKit

struct HunterSettings: View {
    let workspace: HunterWorkspace
    let replayOnboarding: () -> Void
    @Environment(\.requestReview) private var requestReview
    @State private var showsSources = false
    @State private var showsPrivacy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                HunterPageHeader(title: "Settings", subtitle: "Adjust measurements and manage the app.")
                sensitivity
                VStack(spacing: 0) {
                    row("Measurement sources", icon: "antenna.radiowaves.left.and.right") { showsSources = true }
                    Divider().padding(.leading, 48)
                    row("Privacy Policy", icon: "lock.shield") { showsPrivacy = true }
                    Divider().padding(.leading, 48)
                    row("Replay onboarding", icon: "rectangle.on.rectangle") { replayOnboarding() }
                    Divider().padding(.leading, 48)
                    row("Rate App", icon: "star") { requestReview() }
                }
                .padding(.horizontal, 12).hunterGlass()
                Text("SignalHunter \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                    .font(HunterAppearance.mono(10)).foregroundStyle(HunterAppearance.muted)
            }
            .hunterPage()
        }
        .sheet(isPresented: $showsPrivacy) { HunterPrivacyInformation() }
        .sheet(isPresented: $showsSources) { HunterSourceInformation() }
    }

    private var sensitivity: some View {
        VStack(alignment: .leading, spacing: 7) {
            HunterSectionHeading(title: "Peak detection", detail: "\(Int(workspace.sensitivity)) dB")
            Slider(value: Bindable(workspace).sensitivity, in: 6...30, step: 1)
                .accessibilityLabel("Detection margin")
                .accessibilityValue("\(Int(workspace.sensitivity)) decibels")
            Text("How far a peak must rise above the estimated noise floor.")
                .font(HunterAppearance.body(15)).foregroundStyle(HunterAppearance.muted)
            Button("Reset to 12 dB") { workspace.sensitivity = 12 }
                .font(HunterAppearance.strong(15))
                .padding(.top, 4)
        }
        .padding(15).hunterGlass(highlighted: true)
    }

    private func row(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .frame(width: 30, height: 30)
                    .foregroundStyle(HunterAppearance.cyan)
                Text(title).font(HunterAppearance.strong(17))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(HunterAppearance.muted)
            }
            .frame(minHeight: 53)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct HunterSourceInformation: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HunterPageHeader(title: "Measurement sources", subtitle: "Choose a source in the scanner.")
                    panel("Bluetooth LE", "Scan using the iPhone's built-in radio. iOS supplies advertisement RSSI.")
                    panel("Training", "Practice with spectra generated on this iPhone. Every training observation is marked as a simulation.")
                }
                .hunterPage()
            }
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "Measurement sources") { dismiss() } }
        }
    }

    private func panel(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HunterSectionHeading(title: title)
            Text(detail).font(HunterAppearance.body()).foregroundStyle(HunterAppearance.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15).hunterGlass()
    }
}

private struct HunterPrivacyInformation: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HunterSectionHeading(title: "Observations and permissions")
                    Text("SignalHunter stores your journal on this iPhone. Bluetooth access lets you measure the signal strength of nearby devices. You can choose to attach your location when saving a Bluetooth observation.")
                    Text("You can delete observations in the journal or export them to a destination you choose.")
                    HunterSectionHeading(title: "Maps")
                    Text("Apple Maps loads map tiles when you view observations with a saved location.")
                    Link("View published privacy policy", destination: URL(string: "https://www.freeprivacypolicy.com/live/905e5fd2-88be-4ba4-943a-1f3ec1d7109c")!)
                }
                .font(HunterAppearance.body())
                .hunterPage()
            }
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "Privacy Policy") { dismiss() } }
        }
    }
}
