import SwiftUI
import Charts
import StreamKit

/// Interactive force-time chart with tap-to-inspect, annotations, and markers
public struct InteractiveForceChart: View {
    public let samples: [TimedSample]
    public let t0Ms: Int64?
    public let tPeakMs: Int64?
    public let tEndMs: Int64?
    public let threshold: Double

    @State private var selectedPoint: TimedSample?
    @State private var annotations: [ChartAnnotation] = []
    @State private var showAnnotations: Bool = true
    @State private var chartProxy: ChartProxy?

    public init(
        samples: [TimedSample],
        t0Ms: Int64? = nil,
        tPeakMs: Int64? = nil,
        tEndMs: Int64? = nil,
        threshold: Double = 0,
        autoAnnotations: Bool = true
    ) {
        self.samples = samples
        self.t0Ms = t0Ms
        self.tPeakMs = tPeakMs
        self.tEndMs = tEndMs
        self.threshold = threshold

        if autoAnnotations {
            _annotations = State(initialValue: Self.generateAutoAnnotations(
                samples: samples,
                t0Ms: t0Ms,
                tPeakMs: tPeakMs
            ))
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Chart
            Chart {
                // Main force curve
                ForEach(samples, id: \.timestampMs) { sample in
                    LineMark(
                        x: .value("Time", sample.timestampMs),
                        y: .value("Force", sample.value)
                    )
                    .foregroundStyle(.blue)
                    .lineStyle(StrokeStyle(lineWidth: 2))

                    // Impulse fill (area under curve after t0)
                    if let t0 = t0Ms, sample.timestampMs >= t0 {
                        AreaMark(
                            x: .value("Time", sample.timestampMs),
                            y: .value("Force", sample.value)
                        )
                        .foregroundStyle(.blue.opacity(0.1))
                    }
                }

                // Threshold line
                if threshold > 0 {
                    RuleMark(y: .value("Threshold", threshold))
                        .foregroundStyle(.orange.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 5]))
                        .annotation(position: .top, alignment: .trailing) {
                            Text("Threshold: \(String(format: "%.2f N", threshold))")
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .padding(4)
                                .background(Color.white.opacity(0.9))
                                .cornerRadius(4)
                        }
                }

                // T0 marker
                if let t0 = t0Ms {
                    RuleMark(x: .value("T0", t0))
                        .foregroundStyle(.green.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [3, 3]))
                        .annotation(position: .top) {
                            Label("T0", systemImage: "flag.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                                .padding(4)
                                .background(Color.white.opacity(0.9))
                                .cornerRadius(4)
                        }
                }

                // Peak marker
                if let tPeak = tPeakMs,
                   let peakSample = samples.first(where: { $0.timestampMs == tPeak }) {
                    PointMark(
                        x: .value("Time", peakSample.timestampMs),
                        y: .value("Force", peakSample.value)
                    )
                    .foregroundStyle(.red)
                    .symbolSize(100)
                    .annotation(position: .top) {
                        VStack(spacing: 2) {
                            Image(systemName: "star.fill")
                                .foregroundStyle(.red)
                            Text("Peak")
                                .font(.caption2)
                                .bold()
                            Text(String(format: "%.2f N", peakSample.value))
                                .font(.caption2)
                        }
                        .padding(6)
                        .background(Color.white.opacity(0.95))
                        .cornerRadius(6)
                        .shadow(radius: 2)
                    }
                }

                // Custom annotations
                if showAnnotations {
                    ForEach(annotations) { annotation in
                        if let sample = samples.first(where: { $0.timestampMs == annotation.timestampMs }) {
                            PointMark(
                                x: .value("Time", sample.timestampMs),
                                y: .value("Force", sample.value)
                            )
                            .foregroundStyle(annotation.color)
                            .symbolSize(80)
                            .annotation(position: annotation.position) {
                                annotationLabel(annotation)
                            }
                        }
                    }
                }

                // Selected point
                if let selected = selectedPoint {
                    RuleMark(x: .value("Selected", selected.timestampMs))
                        .foregroundStyle(.gray.opacity(0.3))
                    RuleMark(y: .value("Selected", selected.value))
                        .foregroundStyle(.gray.opacity(0.3))

                    PointMark(
                        x: .value("Time", selected.timestampMs),
                        y: .value("Force", selected.value)
                    )
                    .foregroundStyle(.purple)
                    .symbolSize(120)
                }
            }
            .chartYAxisLabel("Force (N)")
            .chartXAxisLabel("Time (ms)")
            .chartXScale(domain: .automatic)
            .chartYScale(domain: .automatic)
            .frame(height: 280)

            // Note: Interactive point selection requires chartXSelection API in iOS 17+
            // Simplified version without tap-to-select for now

            // Controls
            HStack {
                Toggle("Annotations", isOn: $showAnnotations)
                    .toggleStyle(.button)
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                Spacer()
            }
            .padding(.top, 8)
            .font(.caption)
        }
    }

    // MARK: - Components

    private func selectedPointInfo(_ point: TimedSample) -> some View {
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Time").font(.caption2).foregroundStyle(.secondary)
                Text("\(point.timestampMs) ms").font(.caption).bold()
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Force").font(.caption2).foregroundStyle(.secondary)
                Text(String(format: "%.3f N", point.value)).font(.caption).bold()
            }

            if let t0 = t0Ms, point.timestampMs >= t0 {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Δ from T0").font(.caption2).foregroundStyle(.secondary)
                    Text("\(point.timestampMs - t0) ms").font(.caption).bold()
                }
            }

            if samples.count > 1, let idx = samples.firstIndex(where: { $0.timestampMs == point.timestampMs }), idx > 0 {
                let velocity = calculateVelocity(current: samples[idx], previous: samples[idx - 1])
                VStack(alignment: .leading, spacing: 2) {
                    Text("Velocity").font(.caption2).foregroundStyle(.secondary)
                    Text(String(format: "%.1f N/s", velocity)).font(.caption).bold()
                }
            }

            Spacer()
        }
        .padding(10)
        .background(Color.purple.opacity(0.1))
        .cornerRadius(8)
    }

    private func annotationLabel(_ annotation: ChartAnnotation) -> some View {
        VStack(spacing: 2) {
            Image(systemName: annotation.icon)
                .foregroundStyle(annotation.color)
                .font(.caption)
            Text(annotation.label)
                .font(.caption2)
                .bold()
        }
        .padding(4)
        .background(Color.white.opacity(0.95))
        .cornerRadius(4)
        .shadow(radius: 1)
    }

    // MARK: - Helpers

    private func calculateVelocity(current: TimedSample, previous: TimedSample) -> Double {
        let dt = Double(current.timestampMs - previous.timestampMs) / 1000.0
        guard dt > 0 else { return 0 }
        return (current.value - previous.value) / dt
    }

    private func addAnnotation(at point: TimedSample) {
        let annotation = ChartAnnotation(
            timestampMs: point.timestampMs,
            label: "Note",
            icon: "note.text",
            color: .orange,
            position: .top
        )
        annotations.append(annotation)
    }

    private static func generateAutoAnnotations(
        samples: [TimedSample],
        t0Ms: Int64?,
        tPeakMs: Int64?
    ) -> [ChartAnnotation] {
        var annotations: [ChartAnnotation] = []

        // Find rapid force development zones (high velocity)
        if samples.count > 10 {
            var maxVelocity: Double = 0
            var maxVelocityTime: Int64 = 0

            for i in 1..<samples.count {
                let dt = Double(samples[i].timestampMs - samples[i-1].timestampMs) / 1000.0
                guard dt > 0 else { continue }
                let velocity = (samples[i].value - samples[i-1].value) / dt

                if velocity > maxVelocity {
                    maxVelocity = velocity
                    maxVelocityTime = samples[i].timestampMs
                }
            }

            if maxVelocity > 10.0 {
                annotations.append(ChartAnnotation(
                    timestampMs: maxVelocityTime,
                    label: "Max RFD",
                    icon: "bolt.fill",
                    color: .orange,
                    position: .top
                ))
            }
        }

        return annotations
    }
}

// MARK: - Supporting Types

public struct ChartAnnotation: Identifiable {
    public let id = UUID()
    public let timestampMs: Int64
    public let label: String
    public let icon: String
    public let color: Color
    public let position: AnnotationPosition

    public init(timestampMs: Int64, label: String, icon: String, color: Color, position: AnnotationPosition) {
        self.timestampMs = timestampMs
        self.label = label
        self.icon = icon
        self.color = color
        self.position = position
    }
}

// MARK: - Preview

#Preview {
    let samples = (0..<1000).map { i in
        let t = Int64(i * 5)
        let v = sin(Double(i) / 100.0) * 2.0 + 1.0
        return TimedSample(timestampMs: t, value: max(0, v))
    }

    InteractiveForceChart(
        samples: samples,
        t0Ms: 500,
        tPeakMs: 2500,
        threshold: 0.5
    )
    .padding()
}
