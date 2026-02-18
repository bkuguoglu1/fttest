import SwiftUI
import Charts
import StreamKit
import Domain

// MARK: - Velocity Chart (1st Derivative)

public struct VelocityChart: View {
    public let samples: [TimedSample]
    public let showAsArea: Bool

    public init(samples: [TimedSample], showAsArea: Bool = false) {
        self.samples = samples
        self.showAsArea = showAsArea
    }

    public var body: some View {
        let velocity = computeVelocity(samples: samples)

        Chart(velocity, id: \.timestampMs) { sample in
            if showAsArea {
                AreaMark(
                    x: .value("Time (ms)", sample.timestampMs),
                    y: .value("Velocity (N/s)", sample.value)
                )
                .foregroundStyle(.blue.opacity(0.3))
            } else {
                LineMark(
                    x: .value("Time (ms)", sample.timestampMs),
                    y: .value("Velocity (N/s)", sample.value)
                )
                .foregroundStyle(.blue)
            }
        }
        .chartYAxisLabel("Velocity (N/s)")
        .chartXAxisLabel("Time (ms)")
    }

    private func computeVelocity(samples: [TimedSample]) -> [TimedSample] {
        guard samples.count > 1 else { return [] }
        var velocity: [TimedSample] = []

        for i in 1..<samples.count {
            let dt = Double(samples[i].timestampMs - samples[i-1].timestampMs) / 1000.0
            guard dt > 0 else { continue }
            let dF = samples[i].value - samples[i-1].value
            let vel = dF / dt
            velocity.append(TimedSample(timestampMs: samples[i].timestampMs, value: vel))
        }

        return velocity
    }
}

// MARK: - Power Chart

public struct PowerChart: View {
    public let samples: [TimedSample]

    public init(samples: [TimedSample]) {
        self.samples = samples
    }

    public var body: some View {
        let power = computePower(samples: samples)

        Chart(power, id: \.timestampMs) { sample in
            AreaMark(
                x: .value("Time (ms)", sample.timestampMs),
                y: .value("Power (W)", sample.value)
            )
            .foregroundStyle(
                .linearGradient(
                    colors: [.purple, .pink],
                    startPoint: .bottom,
                    endPoint: .top
                )
            )
        }
        .chartYAxisLabel("Power (W)")
        .chartXAxisLabel("Time (ms)")
    }

    private func computePower(samples: [TimedSample]) -> [TimedSample] {
        guard samples.count > 1 else { return [] }
        var power: [TimedSample] = []

        for i in 1..<samples.count {
            let dt = Double(samples[i].timestampMs - samples[i-1].timestampMs) / 1000.0
            guard dt > 0 else { continue }

            let force = (samples[i].value + samples[i-1].value) / 2.0
            let dF = samples[i].value - samples[i-1].value
            let velocity = dF / dt

            // Power = Force × Velocity
            let p = abs(force * velocity)
            power.append(TimedSample(timestampMs: samples[i].timestampMs, value: p))
        }

        return power
    }
}

// MARK: - RFD Over Time Chart

public struct RFDTimeChart: View {
    public let samples: [TimedSample]
    public let t0Ms: Int64
    public let windowMs: Int64

    public init(samples: [TimedSample], t0Ms: Int64, windowMs: Int64 = 100) {
        self.samples = samples
        self.t0Ms = t0Ms
        self.windowMs = windowMs
    }

    public var body: some View {
        let rfdSeries = computeRFDSeries(samples: samples, t0Ms: t0Ms, windowMs: windowMs)

        Chart(rfdSeries, id: \.timestampMs) { sample in
            LineMark(
                x: .value("Time (ms)", sample.timestampMs),
                y: .value("RFD (N/s)", sample.value)
            )
            .foregroundStyle(.orange)
            .lineStyle(StrokeStyle(lineWidth: 2))
        }
        .chartYAxisLabel("RFD (N/s)")
        .chartXAxisLabel("Time (ms)")
    }

    private func computeRFDSeries(samples: [TimedSample], t0Ms: Int64, windowMs: Int64) -> [TimedSample] {
        let afterT0 = samples.filter { $0.timestampMs >= t0Ms }
        guard afterT0.count > 2 else { return [] }

        var rfdSeries: [TimedSample] = []

        for i in 1..<afterT0.count {
            let windowStart = afterT0[i].timestampMs - windowMs
            let windowSamples = afterT0.filter { $0.timestampMs >= windowStart && $0.timestampMs <= afterT0[i].timestampMs }

            guard windowSamples.count >= 2 else { continue }

            // Linear regression over window
            let n = Double(windowSamples.count)
            let sumT = windowSamples.map { Double($0.timestampMs) }.reduce(0, +)
            let sumF = windowSamples.map { $0.value }.reduce(0, +)
            let sumTF = windowSamples.map { Double($0.timestampMs) * $0.value }.reduce(0, +)
            let sumT2 = windowSamples.map { Double($0.timestampMs) * Double($0.timestampMs) }.reduce(0, +)

            let denominator = n * sumT2 - sumT * sumT
            guard denominator != 0 else { continue }

            let slope = (n * sumTF - sumT * sumF) / denominator
            let rfd = slope * 1000.0 // Convert from N/ms to N/s

            rfdSeries.append(TimedSample(timestampMs: afterT0[i].timestampMs, value: rfd))
        }

        return rfdSeries
    }
}

// MARK: - Bilateral Comparison Chart

public struct BilateralComparisonChart: View {
    public let leftSamples: [TimedSample]
    public let rightSamples: [TimedSample]
    public let leftT0Ms: Int64
    public let rightT0Ms: Int64

    public init(leftSamples: [TimedSample], rightSamples: [TimedSample], leftT0Ms: Int64, rightT0Ms: Int64) {
        self.leftSamples = leftSamples
        self.rightSamples = rightSamples
        self.leftT0Ms = leftT0Ms
        self.rightT0Ms = rightT0Ms
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Aligned overlay chart
            Chart {
                ForEach(alignSamples(leftSamples, t0: leftT0Ms), id: \.timestampMs) { sample in
                    LineMark(
                        x: .value("Time (ms)", sample.timestampMs),
                        y: .value("Force (N)", sample.value)
                    )
                    .foregroundStyle(by: .value("Side", "Left"))
                }

                ForEach(alignSamples(rightSamples, t0: rightT0Ms), id: \.timestampMs) { sample in
                    LineMark(
                        x: .value("Time (ms)", sample.timestampMs),
                        y: .value("Force (N)", sample.value)
                    )
                    .foregroundStyle(by: .value("Side", "Right"))
                }
            }
            .chartForegroundStyleScale([
                "Left": .blue,
                "Right": .red
            ])
            .chartYAxisLabel("Force (N)")
            .chartXAxisLabel("Time from threshold (ms)")
            .frame(height: 200)

            // Asymmetry metrics
            asymmetryMetrics
        }
    }

    private var asymmetryMetrics: some View {
        let leftPeak = leftSamples.map(\.value).max() ?? 0
        let rightPeak = rightSamples.map(\.value).max() ?? 0
        let asymmetry = calculateAsymmetry(left: leftPeak, right: rightPeak)

        return HStack(spacing: 20) {
            VStack(alignment: .leading) {
                Text("Left Peak").font(.caption).foregroundStyle(.secondary)
                Text(String(format: "%.2f N", leftPeak)).font(.headline).foregroundStyle(.blue)
            }

            VStack(alignment: .leading) {
                Text("Right Peak").font(.caption).foregroundStyle(.secondary)
                Text(String(format: "%.2f N", rightPeak)).font(.headline).foregroundStyle(.red)
            }

            Spacer()

            VStack(alignment: .trailing) {
                Text("Asymmetry").font(.caption).foregroundStyle(.secondary)
                Text(String(format: "%.1f%%", asymmetry))
                    .font(.headline)
                    .foregroundStyle(asymmetryColor(asymmetry))
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.1)))
    }

    private func alignSamples(_ samples: [TimedSample], t0: Int64) -> [TimedSample] {
        return samples
            .filter { $0.timestampMs >= t0 }
            .map { TimedSample(timestampMs: $0.timestampMs - t0, value: $0.value) }
    }

    private func calculateAsymmetry(left: Double, right: Double) -> Double {
        let max = Swift.max(left, right)
        let min = Swift.min(left, right)
        guard max > 0 else { return 0 }
        return ((max - min) / max) * 100.0
    }

    private func asymmetryColor(_ asymmetry: Double) -> Color {
        if asymmetry < 10 {
            return .green
        } else if asymmetry < 20 {
            return .orange
        } else {
            return .red
        }
    }
}

// MARK: - Phase Analysis Chart

public struct PhaseAnalysisChart: View {
    public let samples: [TimedSample]
    public let t0Ms: Int64
    public let tPeakMs: Int64

    public init(samples: [TimedSample], t0Ms: Int64, tPeakMs: Int64) {
        self.samples = samples
        self.t0Ms = t0Ms
        self.tPeakMs = tPeakMs
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Phase Analysis").font(.headline)

            Chart(samples, id: \.timestampMs) { sample in
                LineMark(
                    x: .value("Time (ms)", sample.timestampMs),
                    y: .value("Force (N)", sample.value)
                )
                .foregroundStyle(.primary)

                // Rising phase (t0 to peak)
                if sample.timestampMs >= t0Ms && sample.timestampMs <= tPeakMs {
                    AreaMark(
                        x: .value("Time (ms)", sample.timestampMs),
                        y: .value("Force (N)", sample.value)
                    )
                    .foregroundStyle(.green.opacity(0.2))
                }

                // Decay phase (after peak)
                if sample.timestampMs > tPeakMs {
                    AreaMark(
                        x: .value("Time (ms)", sample.timestampMs),
                        y: .value("Force (N)", sample.value)
                    )
                    .foregroundStyle(.orange.opacity(0.2))
                }
            }
            .chartYAxisLabel("Force (N)")
            .chartXAxisLabel("Time (ms)")
            .frame(height: 180)

            phaseMetrics
        }
    }

    private var phaseMetrics: some View {
        let risingPhase = samples.filter { $0.timestampMs >= t0Ms && $0.timestampMs <= tPeakMs }
        let decayPhase = samples.filter { $0.timestampMs > tPeakMs }

        let risingImpulse = calculateImpulse(risingPhase)
        let decayImpulse = calculateImpulse(decayPhase)
        let totalImpulse = risingImpulse + decayImpulse

        return HStack(spacing: 16) {
            phaseMetricTile("Rising Phase", risingImpulse, color: .green)
            phaseMetricTile("Decay Phase", decayImpulse, color: .orange)
            phaseMetricTile("Total Impulse", totalImpulse, color: .blue)
        }
    }

    private func phaseMetricTile(_ title: String, _ value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(String(format: "%.2f N·s", value))
                .font(.caption)
                .bold()
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 6).fill(color.opacity(0.1)))
    }

    private func calculateImpulse(_ samples: [TimedSample]) -> Double {
        guard samples.count > 1 else { return 0 }
        var impulse = 0.0

        for i in 1..<samples.count {
            let dt = Double(samples[i].timestampMs - samples[i-1].timestampMs) / 1000.0
            let avgForce = (samples[i].value + samples[i-1].value) / 2.0
            impulse += avgForce * dt
        }

        return impulse
    }
}

// MARK: - Normative Comparison Chart

public struct NormativeComparisonChart: View {
    public let result: Domain.TestResult
    public let normatives: Domain.NormativeData

    public init(result: Domain.TestResult, normatives: Domain.NormativeData) {
        self.result = result
        self.normatives = normatives
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Normative Comparison").font(.headline)

            VStack(spacing: 10) {
                normativeBar(
                    title: "Peak Force",
                    value: result.peak,
                    normatives: normatives.peak,
                    unit: "N"
                )

                normativeBar(
                    title: "RFD",
                    value: result.rfd,
                    normatives: normatives.rfd,
                    unit: "N/s"
                )

                normativeBar(
                    title: "Impulse",
                    value: result.impulse,
                    normatives: normatives.impulse,
                    unit: "N·s"
                )
            }
        }
    }

    private func normativeBar(title: String, value: Double, normatives: Domain.PercentileData, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Text(String(format: "%.2f %@", value, unit))
                    .font(.subheadline)
                    .bold()
                percentileBadge(value: value, normatives: normatives)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    // Background bands
                    HStack(spacing: 0) {
                        Rectangle().fill(Color.red.opacity(0.2))
                            .frame(width: geo.size.width * 0.2)
                        Rectangle().fill(Color.orange.opacity(0.2))
                            .frame(width: geo.size.width * 0.3)
                        Rectangle().fill(Color.green.opacity(0.2))
                            .frame(width: geo.size.width * 0.5)
                    }

                    // Percentile markers
                    percentileMarker(at: normatives.p25, width: geo.size.width, normatives: normatives)
                    percentileMarker(at: normatives.p50, width: geo.size.width, normatives: normatives)
                    percentileMarker(at: normatives.p75, width: geo.size.width, normatives: normatives)

                    // Value indicator
                    Circle()
                        .fill(Color.primary)
                        .frame(width: 12, height: 12)
                        .offset(x: calculatePosition(value: value, width: geo.size.width, normatives: normatives))
                }
            }
            .frame(height: 30)
            .cornerRadius(4)
        }
    }

    private func percentileBadge(value: Double, normatives: Domain.PercentileData) -> some View {
        let percentile = calculatePercentile(value: value, normatives: normatives)
        let color: Color
        if percentile >= 75 {
            color = .green
        } else if percentile >= 50 {
            color = .orange
        } else {
            color = .red
        }

        return Text("\(Int(percentile))th")
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.2)))
            .foregroundStyle(color)
    }

    private func percentileMarker(at value: Double, width: CGFloat, normatives: Domain.PercentileData) -> some View {
        Rectangle()
            .fill(Color.gray)
            .frame(width: 1, height: 30)
            .offset(x: calculatePosition(value: value, width: width, normatives: normatives))
    }

    private func calculatePosition(value: Double, width: CGFloat, normatives: Domain.PercentileData) -> CGFloat {
        let range = normatives.max - normatives.min
        guard range > 0 else { return 0 }
        let normalized = (value - normatives.min) / range
        return CGFloat(max(0, min(1, normalized))) * width
    }

    private func calculatePercentile(value: Double, normatives: Domain.PercentileData) -> Double {
        if value >= normatives.p75 { return 75 + (value - normatives.p75) / (normatives.max - normatives.p75) * 25 }
        if value >= normatives.p50 { return 50 + (value - normatives.p50) / (normatives.p75 - normatives.p50) * 25 }
        if value >= normatives.p25 { return 25 + (value - normatives.p25) / (normatives.p50 - normatives.p25) * 25 }
        return (value - normatives.min) / (normatives.p25 - normatives.min) * 25
    }
}

// MARK: - Supporting Types
// Note: PercentileData and NormativeData are now defined in Domain module
