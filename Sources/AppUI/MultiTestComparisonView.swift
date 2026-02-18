import SwiftUI
import Charts
import Domain
import StreamKit

/// Advanced multi-test comparison with statistical analysis
public struct MultiTestComparisonView: View {
    @State private var selectedTests: Set<UUID> = []
    @State private var alignmentMode: AlignmentMode = .t0
    @State private var displayMode: DisplayMode = .overlay
    @State private var showStatistics: Bool = true

    public let tests: [TestData]

    public init(tests: [TestData]) {
        self.tests = tests
        // Auto-select up to 5 most recent tests
        _selectedTests = State(initialValue: Set(tests.prefix(5).map(\.id)))
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Controls
                controlPanel

                // Main comparison chart
                comparisonChart

                // Statistical summary
                if showStatistics {
                    statisticalSummary
                }

                // Individual test cards
                testCardsGrid
            }
            .padding()
        }
        .navigationTitle("Compare Tests")
    }

    // MARK: - Control Panel

    private var controlPanel: some View {
        VStack(spacing: 12) {
            // Test selector
            VStack(alignment: .leading, spacing: 8) {
                Text("Select Tests (\(selectedTests.count)/\(tests.count))")
                    .font(.subheadline)
                    .bold()

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(tests) { test in
                            testChip(test)
                        }
                    }
                }
            }

            Divider()

            // Display options
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Alignment").font(.caption).foregroundStyle(.secondary)
                    Picker("Alignment", selection: $alignmentMode) {
                        ForEach(AlignmentMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Display").font(.caption).foregroundStyle(.secondary)
                    Picker("Display", selection: $displayMode) {
                        ForEach(DisplayMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }

            Toggle("Show Statistics", isOn: $showStatistics)
                .toggleStyle(.button)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding()
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }

    private func testChip(_ test: TestData) -> some View {
        Button {
            if selectedTests.contains(test.id) {
                selectedTests.remove(test.id)
            } else if selectedTests.count < 10 {
                selectedTests.insert(test.id)
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: selectedTests.contains(test.id) ? "checkmark.circle.fill" : "circle")
                    .font(.caption)

                VStack(alignment: .leading, spacing: 2) {
                    Text(test.date.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption2)
                    Text(String(format: "%.1f N", test.result.peak))
                        .font(.caption2)
                        .bold()
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(selectedTests.contains(test.id) ? Color.blue.opacity(0.2) : Color.gray.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(selectedTests.contains(test.id) ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Comparison Chart

    private var comparisonChart: some View {
        let selectedTestData = tests.filter { selectedTests.contains($0.id) }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Force-Time Comparison")
                    .font(.headline)
                Spacer()
                Text("\(selectedTests.count) tests")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Chart {
                ForEach(selectedTestData) { test in
                    let alignedSamples = alignSamples(test.samples, test: test)

                    if displayMode == .overlay {
                        ForEach(alignedSamples, id: \.timestampMs) { sample in
                            LineMark(
                                x: .value("Time", sample.timestampMs),
                                y: .value("Force", sample.value)
                            )
                            .foregroundStyle(by: .value("Test", test.label))
                        }
                    } else {
                        ForEach(alignedSamples, id: \.timestampMs) { sample in
                            AreaMark(
                                x: .value("Time", sample.timestampMs),
                                y: .value("Force", sample.value)
                            )
                            .foregroundStyle(by: .value("Test", test.label))
                            .opacity(0.3)
                        }
                    }

                    // Peak marker
                    if let peakSample = alignedSamples.max(by: { $0.value < $1.value }) {
                        PointMark(
                            x: .value("Time", peakSample.timestampMs),
                            y: .value("Force", peakSample.value)
                        )
                        .foregroundStyle(by: .value("Test", test.label))
                        .symbolSize(60)
                    }
                }

                // Mean line
                if showStatistics && selectedTestData.count > 1 {
                    let meanSamples = calculateMeanSamples(selectedTestData)
                    ForEach(meanSamples, id: \.timestampMs) { sample in
                        LineMark(
                            x: .value("Time", sample.timestampMs),
                            y: .value("Mean", sample.value)
                        )
                        .foregroundStyle(.black)
                        .lineStyle(StrokeStyle(lineWidth: 3, dash: [5, 5]))
                    }
                }
            }
            .frame(height: 280)
            .chartYAxisLabel("Force (N)")
            .chartXAxisLabel(alignmentLabel)
            .chartLegend(position: .bottom, spacing: 4)
        }
        .padding()
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }

    // MARK: - Statistical Summary

    private var statisticalSummary: some View {
        let selectedTestData = tests.filter { selectedTests.contains($0.id) }
        let stats = calculateStatistics(selectedTestData)

        return VStack(alignment: .leading, spacing: 16) {
            Text("Statistical Summary")
                .font(.headline)

            // Metrics comparison
            VStack(spacing: 12) {
                metricStatRow(
                    title: "Peak Force",
                    mean: stats.peakMean,
                    sd: stats.peakSD,
                    cv: stats.peakCV,
                    range: stats.peakRange,
                    unit: "N"
                )

                metricStatRow(
                    title: "Time to Peak",
                    mean: stats.ttpMean,
                    sd: stats.ttpSD,
                    cv: stats.ttpCV,
                    range: stats.ttpRange,
                    unit: "ms"
                )

                metricStatRow(
                    title: "RFD",
                    mean: stats.rfdMean,
                    sd: stats.rfdSD,
                    cv: stats.rfdCV,
                    range: stats.rfdRange,
                    unit: "N/s"
                )

                metricStatRow(
                    title: "Impulse",
                    mean: stats.impulseMean,
                    sd: stats.impulseSD,
                    cv: stats.impulseCV,
                    range: stats.impulseRange,
                    unit: "N·s"
                )
            }

            // Consistency rating
            consistencyRating(cv: stats.peakCV)
        }
        .padding()
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }

    private func metricStatRow(
        title: String,
        mean: Double,
        sd: Double,
        cv: Double,
        range: ClosedRange<Double>,
        unit: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .bold()

            HStack(spacing: 16) {
                statPill(label: "Mean", value: String(format: "%.2f %@", mean, unit), color: .blue)
                statPill(label: "SD", value: String(format: "%.2f", sd), color: .orange)
                statPill(label: "CV", value: String(format: "%.1f%%", cv), color: cvColor(cv))
                statPill(label: "Range", value: String(format: "%.1f-%.1f", range.lowerBound, range.upperBound), color: .purple)
            }
        }
    }

    private func statPill(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption)
                .bold()
                .foregroundStyle(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 6).fill(color.opacity(0.1)))
    }

    private func consistencyRating(cv: Double) -> some View {
        HStack(spacing: 12) {
            Image(systemName: cv < 10 ? "checkmark.circle.fill" : cv < 20 ? "exclamationmark.triangle.fill" : "xmark.circle.fill")
                .font(.title2)
                .foregroundStyle(cvColor(cv))

            VStack(alignment: .leading, spacing: 4) {
                Text("Consistency Rating")
                    .font(.subheadline)
                    .bold()
                Text(consistencyLabel(cv))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 8).fill(cvColor(cv).opacity(0.1)))
    }

    // MARK: - Test Cards Grid

    private var testCardsGrid: some View {
        let selectedTestData = tests.filter { selectedTests.contains($0.id) }

        return VStack(alignment: .leading, spacing: 12) {
            Text("Test Details")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(selectedTestData) { test in
                    testDetailCard(test)
                }
            }
        }
    }

    private func testDetailCard(_ test: TestData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(test.date.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(test.label)
                        .font(.caption2)
                        .bold()
                }
                Spacer()
            }

            Divider()

            VStack(spacing: 6) {
                metricRow(label: "Peak", value: String(format: "%.2f N", test.result.peak))
                metricRow(label: "TTP", value: String(format: "%lld ms", test.result.timeToPeakMs))
                metricRow(label: "RFD", value: String(format: "%.1f N/s", test.result.rfd))
                metricRow(label: "Impulse", value: String(format: "%.2f N·s", test.result.impulse))
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.gray.opacity(0.05)))
    }

    private func metricRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption2)
                .bold()
        }
    }

    // MARK: - Helpers

    private func alignSamples(_ samples: [TimedSample], test: TestData) -> [TimedSample] {
        switch alignmentMode {
        case .t0:
            let t0 = test.result.t0Ms
            return samples
                .filter { $0.timestampMs >= t0 }
                .map { TimedSample(timestampMs: $0.timestampMs - t0, value: $0.value) }

        case .peak:
            let tPeak = test.result.tPeakMs
            return samples.map { TimedSample(timestampMs: $0.timestampMs - tPeak, value: $0.value) }

        case .absolute:
            return samples
        }
    }

    private var alignmentLabel: String {
        switch alignmentMode {
        case .t0: return "Time from Threshold (ms)"
        case .peak: return "Time from Peak (ms)"
        case .absolute: return "Absolute Time (ms)"
        }
    }

    private func calculateMeanSamples(_ tests: [TestData]) -> [TimedSample] {
        guard !tests.isEmpty else { return [] }

        // Find common time points across all tests
        let allAlignedSamples = tests.map { alignSamples($0.samples, test: $0) }

        // Get all unique timestamps
        var timePoints: Set<Int64> = []
        for samples in allAlignedSamples {
            for sample in samples {
                timePoints.insert(sample.timestampMs)
            }
        }

        // Calculate mean at each time point
        return timePoints.sorted().compactMap { t in
            let values = allAlignedSamples.compactMap { samples -> Double? in
                samples.first(where: { abs($0.timestampMs - t) < 10 })?.value
            }
            guard !values.isEmpty else { return nil }
            let mean = values.reduce(0, +) / Double(values.count)
            return TimedSample(timestampMs: t, value: mean)
        }
    }

    private func calculateStatistics(_ tests: [TestData]) -> Statistics {
        guard !tests.isEmpty else {
            return Statistics(
                peakMean: 0, peakSD: 0, peakCV: 0, peakRange: 0...0,
                ttpMean: 0, ttpSD: 0, ttpCV: 0, ttpRange: 0...0,
                rfdMean: 0, rfdSD: 0, rfdCV: 0, rfdRange: 0...0,
                impulseMean: 0, impulseSD: 0, impulseCV: 0, impulseRange: 0...0
            )
        }

        let peaks = tests.map { $0.result.peak }
        let ttps = tests.map { Double($0.result.timeToPeakMs) }
        let rfds = tests.map { $0.result.rfd }
        let impulses = tests.map { $0.result.impulse }

        return Statistics(
            peakMean: mean(peaks), peakSD: standardDeviation(peaks), peakCV: coefficientOfVariation(peaks), peakRange: (peaks.min() ?? 0)...(peaks.max() ?? 0),
            ttpMean: mean(ttps), ttpSD: standardDeviation(ttps), ttpCV: coefficientOfVariation(ttps), ttpRange: (ttps.min() ?? 0)...(ttps.max() ?? 0),
            rfdMean: mean(rfds), rfdSD: standardDeviation(rfds), rfdCV: coefficientOfVariation(rfds), rfdRange: (rfds.min() ?? 0)...(rfds.max() ?? 0),
            impulseMean: mean(impulses), impulseSD: standardDeviation(impulses), impulseCV: coefficientOfVariation(impulses), impulseRange: (impulses.min() ?? 0)...(impulses.max() ?? 0)
        )
    }

    private func mean(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    private func standardDeviation(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        let m = mean(values)
        let variance = values.map { pow($0 - m, 2) }.reduce(0, +) / Double(values.count - 1)
        return sqrt(variance)
    }

    private func coefficientOfVariation(_ values: [Double]) -> Double {
        let m = mean(values)
        guard m > 0 else { return 0 }
        return (standardDeviation(values) / m) * 100
    }

    private func cvColor(_ cv: Double) -> Color {
        if cv < 10 { return .green }
        if cv < 20 { return .orange }
        return .red
    }

    private func consistencyLabel(_ cv: Double) -> String {
        if cv < 10 { return "Excellent - Very consistent performance" }
        if cv < 20 { return "Good - Moderate variability" }
        return "Fair - High variability, work on consistency"
    }
}

// MARK: - Supporting Types

public struct TestData: Identifiable {
    public let id: UUID
    public let date: Date
    public let label: String
    public let result: TestResult
    public let samples: [TimedSample]

    public init(id: UUID, date: Date, label: String, result: TestResult, samples: [TimedSample]) {
        self.id = id
        self.date = date
        self.label = label
        self.result = result
        self.samples = samples
    }
}

struct Statistics {
    let peakMean: Double
    let peakSD: Double
    let peakCV: Double
    let peakRange: ClosedRange<Double>

    let ttpMean: Double
    let ttpSD: Double
    let ttpCV: Double
    let ttpRange: ClosedRange<Double>

    let rfdMean: Double
    let rfdSD: Double
    let rfdCV: Double
    let rfdRange: ClosedRange<Double>

    let impulseMean: Double
    let impulseSD: Double
    let impulseCV: Double
    let impulseRange: ClosedRange<Double>
}

enum AlignmentMode: String, CaseIterable {
    case t0 = "T0"
    case peak = "Peak"
    case absolute = "Absolute"
}

enum DisplayMode: String, CaseIterable {
    case overlay = "Lines"
    case area = "Area"
}

// MARK: - Preview

#Preview {
    let testData = (0..<8).map { i in
        let samples = (0..<1000).map { j in
            let t = Int64(j * 5)
            let v = sin(Double(j) / 100.0 + Double(i) * 0.3) * (1.5 + Double(i) * 0.2) + 1.0
            return TimedSample(timestampMs: t, value: max(0, v))
        }
        let result = TestResult(
            t0Ms: 100,
            tPeakMs: 500 + Int64(i * 50),
            peak: 1.5 + Double(i) * 0.2,
            timeToPeakMs: 400 + Int64(i * 50),
            impulse: 2.0 + Double(i) * 0.3,
            rfd: 3.0 + Double(i) * 0.5,
            fatigueIndex: 0.7 + Double(i) * 0.03
        )
        return TestData(
            id: UUID(),
            date: Date().addingTimeInterval(Double(-i * 7 * 24 * 3600)),
            label: "Week \(i + 1)",
            result: result,
            samples: samples
        )
    }

    NavigationStack {
        MultiTestComparisonView(tests: testData)
    }
}
