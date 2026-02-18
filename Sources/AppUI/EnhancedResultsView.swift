import SwiftUI
import StreamKit
import ChartsUI
import DeviceKit
import Domain
import Reports
import Charts
#if canImport(UIKit)
import UIKit
#endif

public struct EnhancedResultsView: View {
    public let result: TestResult
    public let samples: [TimedSample]
    @State private var selectedTab: AnalysisTab = .overview
    @State private var xDomain: ClosedRange<Int64>?

    public init(result: TestResult, samples: [TimedSample]) {
        self.result = result
        self.samples = samples
        if let first = samples.first?.timestampMs, let last = samples.last?.timestampMs {
            _xDomain = State(initialValue: first...last)
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Tab Picker
            Picker("Analysis", selection: $selectedTab) {
                ForEach(AnalysisTab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding()

            // Content
            ScrollView {
                VStack(spacing: 20) {
                    switch selectedTab {
                    case .overview:
                        overviewContent
                    case .kinetics:
                        kineticsContent
                    case .phases:
                        phasesContent
                    case .normative:
                        normativeContent
                    }
                }
                .padding()
            }
        }
        .navigationTitle("Results")
#if os(iOS) || os(tvOS) || os(visionOS)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Menu {
                    Button("Share PDF") { shareReportPDF() }
                    Button("Share CSV") { shareCSV() }
                    Button("Share Full Report") { shareFullReport() }
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
            }
        }
#endif
    }

    // MARK: - Overview Tab

    private var overviewContent: some View {
        VStack(spacing: 16) {
            // Summary Metrics
            metricsGrid

            // Primary Force-Time Chart
            VStack(alignment: .leading, spacing: 8) {
                Text("Force-Time Curve").font(.headline)
                LiveForceChart(
                    samples: samples,
                    t0Ms: result.t0Ms,
                    tPeakMs: result.tPeakMs,
                    tEndMs: nil,
                    threshold: 0,
                    showImpulseFill: true,
                    showRFDOverlay: true,
                    showSmoothedOverlay: false,
                    smoothingWindow: 5
                )
                .chartXScale(domain: xDomain ?? defaultDomain)
                .frame(height: 220)
                .gesture(MagnificationGesture().onChanged { scale in
                    guard let dom = xDomain else { return }
                    let mid = (dom.lowerBound + dom.upperBound) / 2
                    let half = Int64(Double(dom.upperBound - dom.lowerBound) / Double(scale))
                    xDomain = (mid - half)...(mid + half)
                })
            }

            // Cumulative Impulse
            VStack(alignment: .leading, spacing: 8) {
                Text("Cumulative Impulse").font(.headline)
                Chart(cumulativeImpulseSeries(samples: samples), id: \.timestampMs) { s in
                    LineMark(x: .value("Time (ms)", s.timestampMs), y: .value("Impulse (N·s)", s.value))
                        .foregroundStyle(.green)
                    AreaMark(x: .value("Time (ms)", s.timestampMs), y: .value("Impulse (N·s)", s.value))
                        .foregroundStyle(.green.opacity(0.2))
                }
                .frame(height: 140)
                .chartYAxisLabel("Cumulative Impulse (N·s)")
            }
        }
    }

    // MARK: - Kinetics Tab

    private var kineticsContent: some View {
        VStack(spacing: 20) {
            // Velocity Chart
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Velocity (1st Derivative)").font(.headline)
                    Spacer()
                    Text("dF/dt").font(.caption).foregroundStyle(.secondary)
                }
                VelocityChart(samples: samples, showAsArea: true)
                    .frame(height: 180)
            }

            // Power Chart
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Power Output").font(.headline)
                    Spacer()
                    Text("Force × Velocity").font(.caption).foregroundStyle(.secondary)
                }
                PowerChart(samples: samples)
                    .frame(height: 180)

                let maxPower = computePower(samples: samples).map(\.value).max() ?? 0
                Text("Peak Power: \(String(format: "%.2f W", maxPower))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            // RFD Over Time
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Rate of Force Development").font(.headline)
                    Spacer()
                    Text("100ms rolling window").font(.caption).foregroundStyle(.secondary)
                }
                RFDTimeChart(samples: samples, t0Ms: result.t0Ms, windowMs: 100)
                    .frame(height: 180)
            }
        }
    }

    // MARK: - Phases Tab

    private var phasesContent: some View {
        VStack(spacing: 20) {
            PhaseAnalysisChart(samples: samples, t0Ms: result.t0Ms, tPeakMs: result.tPeakMs)

            // Phase Timing Breakdown
            VStack(alignment: .leading, spacing: 12) {
                Text("Phase Timing").font(.headline)

                HStack(spacing: 16) {
                    phaseTimingTile(
                        "Time to Peak",
                        value: Double(result.timeToPeakMs),
                        unit: "ms",
                        color: .green
                    )

                    phaseTimingTile(
                        "Total Duration",
                        value: Double(samples.last!.timestampMs - result.t0Ms),
                        unit: "ms",
                        color: .blue
                    )
                }

                // Contraction characteristics
                contractionCharacteristics
            }
        }
    }

    // MARK: - Normative Tab

    private var normativeContent: some View {
        VStack(spacing: 20) {
            NormativeComparisonChart(
                result: result,
                normatives: .adultQuadriceps
            )

            // Interpretation Guide
            interpretationGuide

            // Performance Category
            performanceCategory
        }
    }

    // MARK: - Components

    private var metricsGrid: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                metricTile("Peak Force", String(format: "%.2f N", result.peak), color: .blue)
                metricTile("Time to Peak", String(format: "%lld ms", result.timeToPeakMs), color: .green)
            }
            HStack(spacing: 8) {
                metricTile("RFD", String(format: "%.1f N/s", result.rfd), color: .orange)
                metricTile("Impulse", String(format: "%.2f N·s", result.impulse), color: .purple)
            }
            HStack(spacing: 8) {
                metricTile("Fatigue Index", String(format: "%.0f%%", result.fatigueIndex * 100), color: .red)
                metricTile("Runtime", String(format: "%.2f s", Double(result.tPeakMs - result.t0Ms) / 1000.0), color: .gray)
            }
        }
    }

    private func metricTile(_ title: String, _ value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3).bold().foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(color.opacity(0.1)))
    }

    private func phaseTimingTile(_ title: String, value: Double, unit: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(String(format: "%.0f %@", value, unit))
                .font(.headline)
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(color.opacity(0.1)))
    }

    private var contractionCharacteristics: some View {
        let ttpSec = Double(result.timeToPeakMs) / 1000.0
        let (category, description) = contractionCategory(ttpSec: ttpSec)

        return VStack(alignment: .leading, spacing: 8) {
            Text("Contraction Characteristics").font(.subheadline).bold()

            HStack {
                Image(systemName: category == "Explosive" ? "bolt.fill" : "speedometer")
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(category).font(.subheadline).bold()
                    Text(description).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.1)))
        }
    }

    private func contractionCategory(ttpSec: Double) -> (String, String) {
        if ttpSec < 0.3 {
            return ("Explosive", "Very rapid force development, typical of power athletes")
        } else if ttpSec < 0.6 {
            return ("Fast", "Quick force development, good athletic performance")
        } else if ttpSec < 1.2 {
            return ("Moderate", "Controlled force development")
        } else {
            return ("Gradual", "Slow force development, may indicate weakness or caution")
        }
    }

    private var interpretationGuide: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Interpretation Guide").font(.headline)

            VStack(alignment: .leading, spacing: 6) {
                interpretationRow(color: .green, range: "75th - 100th", meaning: "Excellent - Above average strength")
                interpretationRow(color: .orange, range: "50th - 75th", meaning: "Good - Average strength")
                interpretationRow(color: .red, range: "Below 50th", meaning: "Needs improvement")
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.05)))
        }
    }

    private func interpretationRow(color: Color, range: String, meaning: String) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(color.opacity(0.3))
                .frame(width: 12, height: 12)
            Text(range).font(.caption).frame(width: 80, alignment: .leading)
            Text(meaning).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var performanceCategory: some View {
        let peakPercentile = calculatePercentile(
            value: result.peak,
            normatives: Domain.NormativeData.adultQuadriceps.peak
        )
        let (category, icon, color) = performanceCategoryData(percentile: peakPercentile)

        return VStack(alignment: .leading, spacing: 8) {
            Text("Overall Assessment").font(.headline)

            HStack {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                Text(category)
                    .font(.title3)
                    .bold()
                    .foregroundStyle(color)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(color.opacity(0.1)))
        }
    }

    private func performanceCategoryData(percentile: Double) -> (String, String, Color) {
        if percentile >= 75 {
            return ("Excellent Performance", "star.fill", .green)
        } else if percentile >= 50 {
            return ("Good Performance", "hand.thumbsup.fill", .orange)
        } else {
            return ("Room for Improvement", "arrow.up.circle.fill", .red)
        }
    }

    // MARK: - Helpers

    private var defaultDomain: ClosedRange<Int64> {
        let start = samples.first?.timestampMs ?? 0
        let end = samples.last?.timestampMs ?? start
        return start...end
    }

    private func cumulativeImpulseSeries(samples: [TimedSample]) -> [TimedSample] {
        guard samples.count > 1 else { return samples.map { TimedSample(timestampMs: $0.timestampMs, value: 0) } }
        var out: [TimedSample] = []
        var acc: Double = 0
        for i in 1..<samples.count {
            let dt = Double(samples[i].timestampMs - samples[i-1].timestampMs) / 1000.0
            let area = 0.5 * (samples[i-1].value + samples[i].value) * dt
            acc += area
            out.append(TimedSample(timestampMs: samples[i].timestampMs, value: acc))
        }
        if let firstTs = samples.first?.timestampMs {
            out.insert(TimedSample(timestampMs: firstTs, value: 0), at: 0)
        }
        return out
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
            let p = abs(force * velocity)
            power.append(TimedSample(timestampMs: samples[i].timestampMs, value: p))
        }

        return power
    }

    private func calculatePercentile(value: Double, normatives: Domain.PercentileData) -> Double {
        if value >= normatives.p75 { return 75 + (value - normatives.p75) / (normatives.max - normatives.p75) * 25 }
        if value >= normatives.p50 { return 50 + (value - normatives.p50) / (normatives.p75 - normatives.p50) * 25 }
        if value >= normatives.p25 { return 25 + (value - normatives.p25) / (normatives.p50 - normatives.p25) * 25 }
        return (value - normatives.min) / (normatives.p25 - normatives.min) * 25
    }

    // MARK: - Export Actions

#if canImport(UIKit)
    private func shareReportPDF() {
        let generator = PDFReportGenerator()
        let device = Device(name: "FET-Dev")
        let branding = ReportBranding(clinicName: "Your Clinic")
        let ctx = ReportContext(patient: "Test Patient", sessionDate: Date(), device: device, calibration: nil, result: result, samples: samples)
        let pdfData = (try? generator.generatePDF(context: ctx, branding: branding, chartImage: nil)) ?? Data()
        presentShare(data: pdfData, fileName: "FET_Report.pdf")
    }

    private func shareCSV() {
        let exporter = CSVExporter()
        let data = exporter.makeCSV(samples: samples, summary: result)
        presentShare(data: data, fileName: "FET_Samples.csv")
    }

    private func shareFullReport() {
        let generator = PDFReportGenerator()
        let device = Device(name: "FET-Dev")
        let branding = ReportBranding(clinicName: "Your Clinic")
        let ctx = ReportContext(patient: "Test Patient", sessionDate: Date(), device: device, calibration: nil, result: result, samples: samples)
        let pdfData = (try? generator.generatePDF(context: ctx, branding: branding, chartImage: nil)) ?? Data()
        presentShare(data: pdfData, fileName: "FET_Full_Report.pdf")
    }

    private func presentShare(data: Data, fileName: String) {
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(fileName)
        try? data.write(to: tmp)
        let av = UIActivityViewController(activityItems: [tmp], applicationActivities: nil)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.keyWindow?.rootViewController else { return }
        root.present(av, animated: true)
    }
#else
    private func shareReportPDF() {}
    private func shareCSV() {}
    private func shareFullReport() {}
    private func presentShare(data: Data, fileName: String) {}
#endif
}

// MARK: - Analysis Tabs

enum AnalysisTab: String, CaseIterable {
    case overview = "Overview"
    case kinetics = "Kinetics"
    case phases = "Phases"
    case normative = "Normative"
}

// MARK: - Preview

#Preview {
    let samples = (0..<1000).map { i in
        let t = Double(i) * 5.0
        let v = sin(Double(i) / 100.0) * 2.0
        return TimedSample(timestampMs: Int64(t), value: max(0, v))
    }
    let res = TestResult(t0Ms: 100, tPeakMs: 500, peak: 2.0, timeToPeakMs: 400, impulse: 3.5, rfd: 5.0, fatigueIndex: 0.75)
    NavigationStack {
        EnhancedResultsView(result: res, samples: samples)
    }
}
