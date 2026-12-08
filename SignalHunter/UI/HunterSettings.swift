import SwiftUI
import StoreKit

struct HunterSettings: View {
    let workspace: HunterWorkspace
    let replayOnboarding: () -> Void
    @Environment(\.requestReview) private var requestReview
    @State private var showsReceivers = false
    @State private var showsPrivacy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                HunterPageHeader(title: "Settings", subtitle: "Adjust measurements and manage the app.")
                sensitivity
                VStack(spacing: 0) {
                    row("Receiver status", icon: "antenna.radiowaves.left.and.right") { showsReceivers = true }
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
        .sheet(isPresented: $showsReceivers) { HunterReceiverInformation(relayConfigured: workspace.relayConfigured) }
        .sheet(isPresented: $showsPrivacy) { HunterPrivacyPolicy() }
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

struct HunterReceiverInformation: View {
    let relayConfigured: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HunterPageHeader(title: "Receiver status", subtitle: relayConfigured ? "A relay is bundled with this build." : "This build has no hosted relay.")
                    panel("Bluetooth LE", "Scan using the iPhone's built-in radio. iOS supplies advertisement RSSI.")
                    panel("RTL-SDR station", "The relay streams relative power from a running station. Available bands depend on the attached receiver and its sweep schedule.")
                    panel("Training", "Practice with generated spectra on or offline. Every training observation is marked as a simulation.")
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
