import SwiftUI

enum HunterChartMode: String, CaseIterable, Identifiable {
    case spectrum = "Spectrum"
    case waterfall = "Waterfall"
    var id: String { rawValue }
}

struct HunterSpectrumCanvas: View {
    let sweep: HunterSweep?
    var band: HunterBand
    var held: [Double] = []
    var selectedFrequency: Double?
    var inspect: ((Double) -> Void)?

    var body: some View {
        VStack(spacing: 5) {
            chart
            HStack {
                Text(HunterFormat.frequency(band.range.lowerBound))
                Spacer()
                Text(HunterFormat.frequency((band.range.lowerBound + band.range.upperBound) / 2))
                Spacer()
                Text(HunterFormat.frequency(band.range.upperBound) + " MHz")
            }
            .font(HunterAppearance.mono(9))
            .foregroundStyle(HunterAppearance.muted)
            .padding(.leading, 35)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(band.title) spectrum")
        .accessibilityValue(sweep.map { "Peak \(HunterFormat.level($0.bins.max() ?? 0)) relative decibels" } ?? "No data")
    }

    private var chart: some View {
        Canvas { context, size in
            let plot = CGRect(x: 34, y: 8, width: max(1, size.width - 36), height: max(1, size.height - 20))
            let levels = sweep?.bins ?? []
            let range = HunterAnalysis.displayRange(levels + held)
            drawGrid(in: context, plot: plot, range: range)
            if levels.count > 1 {
                let live = trace(levels, plot: plot, range: range)
                var area = live
                area.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
                area.addLine(to: CGPoint(x: plot.minX, y: plot.maxY))
                area.closeSubpath()
                context.fill(area, with: .linearGradient(
                    Gradient(colors: [HunterAppearance.cyan.opacity(0.48), HunterAppearance.cyan.opacity(0.015)]),
                    startPoint: CGPoint(x: plot.midX, y: plot.minY),
                    endPoint: CGPoint(x: plot.midX, y: plot.maxY)
                ))
                if held.count == levels.count {
                    context.stroke(trace(held, plot: plot, range: range), with: .color(HunterAppearance.warm.opacity(0.76)),
                                   style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
                context.stroke(live, with: .color(HunterAppearance.cyan), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
                if let selectedFrequency { drawCursor(in: context, plot: plot, frequency: selectedFrequency) }
            }
        }
        .frame(height: 166)
        .overlay {
            if let inspect, sweep != nil {
                GeometryReader { geometry in
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { gesture in
                            let fraction = Double(min(max((gesture.location.x - 34) / max(1, geometry.size.width - 36), 0), 1))
                            inspect(band.range.lowerBound + fraction * (band.range.upperBound - band.range.lowerBound))
                        })
                }
            }
        }
    }

    private func drawGrid(in context: GraphicsContext, plot: CGRect, range: ClosedRange<Double>) {
        var grid = Path()
        for index in 0...8 {
            let x = plot.minX + plot.width * CGFloat(index) / 8
            grid.move(to: CGPoint(x: x, y: plot.minY))
            grid.addLine(to: CGPoint(x: x, y: plot.maxY))
        }
        for index in 0...4 {
            let fraction = CGFloat(index) / 4
            let y = plot.minY + plot.height * fraction
            grid.move(to: CGPoint(x: plot.minX, y: y))
            grid.addLine(to: CGPoint(x: plot.maxX, y: y))
            let value = range.upperBound - Double(fraction) * (range.upperBound - range.lowerBound)
            context.draw(Text(HunterFormat.level(value)).font(HunterAppearance.mono(9)).foregroundStyle(HunterAppearance.muted),
                         at: CGPoint(x: 0, y: y), anchor: .leading)
        }
        context.stroke(grid, with: .color(HunterAppearance.line.opacity(0.75)), lineWidth: 0.7)
    }

    private func trace(_ values: [Double], plot: CGRect, range: ClosedRange<Double>) -> Path {
        Path { path in
            for (index, value) in values.enumerated() {
                let x = plot.minX + plot.width * CGFloat(index) / CGFloat(max(1, values.count - 1))
                let y = plot.maxY - plot.height * HunterAnalysis.normalized(value, range: range)
                let point = CGPoint(x: x, y: y)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
    }

    private func drawCursor(in context: GraphicsContext, plot: CGRect, frequency: Double) {
        let fraction = (frequency - band.range.lowerBound) / (band.range.upperBound - band.range.lowerBound)
        let x = plot.minX + plot.width * fraction
        let line = Path { path in
            path.move(to: CGPoint(x: x, y: plot.minY))
            path.addLine(to: CGPoint(x: x, y: plot.maxY))
        }
        context.stroke(line, with: .color(HunterAppearance.ink), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
    }
}

struct HunterWaterfallCanvas: View {
    let sweeps: [HunterSweep]
    var band: HunterBand

    var body: some View {
        VStack(spacing: 8) {
            Canvas(rendersAsynchronously: true) { context, size in
                let count = max(42, sweeps.count)
                let height = size.height / CGFloat(count)
                let range = HunterAnalysis.displayRange(sweeps.last?.bins ?? [])
                for (row, sweep) in sweeps.reversed().enumerated() {
                    let width = size.width / CGFloat(max(1, sweep.bins.count))
                    for (column, strength) in sweep.bins.enumerated() {
                        let power = HunterAnalysis.normalized(strength, range: range)
                        let frame = CGRect(x: Double(column) * width, y: Double(row) * height, width: width + 0.30, height: height + 0.30)
                        context.fill(Path(frame), with: .color(color(for: power)))
                    }
                }
            }
            .frame(height: 158)
            .background(HunterAppearance.background)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            HStack {
                Text(HunterFormat.frequency(band.range.lowerBound) + " MHz")
                Spacer()
                Text("NEWEST AT TOP")
                Spacer()
                Text(HunterFormat.frequency(band.range.upperBound) + " MHz")
            }
            .font(HunterAppearance.mono(9))
            .foregroundStyle(HunterAppearance.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Waterfall")
        .accessibilityValue("\(sweeps.count) sweeps. Newest at top.")
    }

    private func color(for power: Double) -> Color {
        if power < 0.62 {
            return Color(red: power * 0.18 + 0.035, green: power * 0.79 + 0.055, blue: power * 1.04 + 0.12)
        }
        let bright = (power - 0.62) / 0.38
        return Color(red: 0.15 + bright * 0.76, green: 0.54 + bright * 0.45, blue: 0.79 + bright * 0.16)
    }
}

struct HunterFindingRow: View {
    let finding: HunterFinding
    let source: HunterSource

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: finding.family.symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(HunterAppearance.cyan)
                .frame(width: 37, height: 37)
                .background(HunterAppearance.cyan.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(finding.frequency.map { HunterFormat.frequency($0) + " MHz" } ?? finding.title)
                    .font(HunterAppearance.strong(17))
                    .lineLimit(2)
                Text(finding.frequency == nil ? "Advertisement RSSI" : finding.family.rawValue)
                    .font(HunterAppearance.body(14)).foregroundStyle(HunterAppearance.muted)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text(HunterFormat.level(finding.level)).font(HunterAppearance.mono(14)).foregroundStyle(HunterAppearance.cyan)
                Text(source.unit).font(HunterAppearance.mono(8)).foregroundStyle(HunterAppearance.muted)
            }
        }
        .padding(9)
        .frame(minHeight: 56)
        .hunterGlass(radius: 14)
        .accessibilityElement(children: .combine)
    }
}

struct HunterFindingSheet: View {
    let finding: HunterFinding
    let source: HunterSource
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HunterPageHeader(
                        title: finding.frequency.map { HunterFormat.frequency($0) + " MHz" } ?? finding.title,
                        subtitle: finding.family.rawValue
                    )
                    VStack(spacing: 11) {
                        HunterKeyValue(name: "Power", value: HunterFormat.level(finding.level) + " " + source.unit)
                        HunterKeyValue(name: "Source", value: source.title)
                        HunterKeyValue(name: "Observed", value: HunterFormat.date(finding.timestamp))
                    }
                    .padding(16).hunterGlass()
                    Text(finding.frequency == nil
                         ? "RSSI is the reported strength of the latest advertisement. Obstructions, antennas, and transmit power affect it."
                         : "The type is estimated from the frequency band. A power sweep cannot identify a transmitter or decode its contents.")
                    .font(HunterAppearance.body()).foregroundStyle(HunterAppearance.muted)
                }
                .hunterPage()
            }
            .background(HunterAtmosphere())
            .toolbar { HunterSheetHeader(title: "Signal details") { dismiss() } }
        }
    }
}
