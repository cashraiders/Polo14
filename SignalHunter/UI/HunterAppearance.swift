import SwiftUI
import CoreText

enum HunterAppearance {
    static let background = Color(red: 0.043, green: 0.059, blue: 0.081)
    static let surface = Color(red: 0.074, green: 0.098, blue: 0.134)
    static let cyan = Color(red: 0.31, green: 0.86, blue: 1)
    static let mint = Color(red: 0.50, green: 0.92, blue: 0.81)
    static let ink = Color(red: 0.91, green: 0.95, blue: 0.98)
    static let muted = Color(red: 0.60, green: 0.67, blue: 0.73)
    static let line = Color(red: 0.20, green: 0.26, blue: 0.32)
    static let warm = Color(red: 1, green: 0.77, blue: 0.49)

    static func registerFonts() {
        for name in ["Barlow-Regular", "Barlow-SemiBold", "SpaceMono-Regular"] {
            let url = Bundle.main.url(forResource: name, withExtension: "ttf") ??
                Bundle.main.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts")
            if let url { CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) }
        }
    }

    static func display(_ size: CGFloat) -> Font { .custom("Barlow-SemiBold", size: size, relativeTo: .largeTitle) }
    static func body(_ size: CGFloat = 17) -> Font { .custom("Barlow-Regular", size: size, relativeTo: .body) }
    static func strong(_ size: CGFloat = 17) -> Font { .custom("Barlow-SemiBold", size: size, relativeTo: .body) }
    static func mono(_ size: CGFloat = 11) -> Font { .custom("SpaceMono-Regular", size: size, relativeTo: .caption) }
}

struct HunterAtmosphere: View {
    var body: some View {
        ZStack {
            HunterAppearance.background
            RadialGradient(
                colors: [Color(red: 0.095, green: 0.20, blue: 0.27), .clear],
                center: .topTrailing, startRadius: 12, endRadius: 470
            )
            RadialGradient(colors: [Color(red: 0.095, green: 0.13, blue: 0.20), .clear],
                           center: .bottomLeading, startRadius: 4, endRadius: 370)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct HunterGlass: ViewModifier {
    var radius: CGFloat = 22
    var highlighted = false

    func body(content: Content) -> some View {
        content
            .background {
                let shape = RoundedRectangle(cornerRadius: radius)
                shape.fill(.ultraThinMaterial)
                    .overlay {
                        shape.fill(LinearGradient(
                            colors: [HunterAppearance.surface.opacity(0.68), HunterAppearance.background.opacity(0.86)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                    }
                    .overlay {
                        shape.strokeBorder(LinearGradient(
                            colors: [highlighted ? HunterAppearance.cyan.opacity(0.42) : .white.opacity(0.16),
                                     HunterAppearance.line.opacity(0.55)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                    }
            }
    }
}

extension View {
    func hunterGlass(radius: CGFloat = 22, highlighted: Bool = false) -> some View {
        modifier(HunterGlass(radius: radius, highlighted: highlighted))
    }

    func hunterPage() -> some View {
        self
            .frame(maxWidth: 560)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 26)
            .frame(maxWidth: .infinity)
    }
}

struct HunterPrimaryStyle: ButtonStyle {
    var filled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HunterAppearance.strong(17))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 51)
            .foregroundStyle(filled ? HunterAppearance.background : HunterAppearance.cyan)
            .background {
                RoundedRectangle(cornerRadius: 15)
                    .fill(filled ? HunterAppearance.cyan : HunterAppearance.cyan.opacity(0.10))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 15).strokeBorder(HunterAppearance.cyan.opacity(filled ? 0 : 0.25))
            }
            .opacity(configuration.isPressed ? 0.70 : 1)
    }
}

struct HunterIconButton: View {
    let icon: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .frame(width: 45, height: 45)
                .foregroundStyle(HunterAppearance.ink)
                .hunterGlass(radius: 15)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

struct HunterPageHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(HunterAppearance.display(43)).accessibilityAddTraits(.isHeader)
            Text(subtitle).font(HunterAppearance.body()).foregroundStyle(HunterAppearance.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct HunterSectionHeading: View {
    var title: String
    var detail: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(HunterAppearance.strong(22)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let detail {
                Text(detail).font(HunterAppearance.mono(10)).foregroundStyle(HunterAppearance.muted)
            }
        }
    }
}

struct HunterEmptyCard: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol).font(.system(size: 23, weight: .medium)).foregroundStyle(HunterAppearance.cyan)
            Text(title).font(HunterAppearance.strong(21))
            Text(detail).font(HunterAppearance.body()).foregroundStyle(HunterAppearance.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .hunterGlass()
    }
}

struct HunterStatusTag: View {
    var title: String
    var color = HunterAppearance.cyan

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(title).font(HunterAppearance.mono(9)).lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(color.opacity(0.10), in: Capsule())
    }
}

struct HunterKeyValue: View {
    let name: String
    let value: String

    var body: some View {
        HStack {
            Text(name).font(HunterAppearance.body()).foregroundStyle(HunterAppearance.muted)
            Spacer()
            Text(value).font(HunterAppearance.strong()).multilineTextAlignment(.trailing)
        }
    }
}

struct HunterFormField: View {
    let title: String
    let prompt: String
    @Binding var value: String
    var multiLine = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(HunterAppearance.strong(16))
            TextField(prompt, text: $value, axis: multiLine ? .vertical : .horizontal)
                .font(HunterAppearance.body(18))
                .lineLimit(multiLine ? 3...5 : 1...1)
                .padding(13)
                .background(HunterAppearance.background.opacity(0.76), in: RoundedRectangle(cornerRadius: 12))
                .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(HunterAppearance.line) }
                .accessibilityLabel(title)
        }
    }
}

struct HunterSheetHeader: ToolbarContent {
    let title: String
    let dismiss: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Text(title).font(HunterAppearance.strong(19))
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Done", action: dismiss)
                .font(HunterAppearance.strong(17))
        }
    }
}
