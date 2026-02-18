import SwiftUI
import Charts
import Domain
import StreamKit
import ChartsUI
import Persistence

/// Comprehensive demo showcasing all features with realistic sample data
public struct DemoModeShowcase: View {
    @State private var selectedDemo: DemoType = .athleteProgress
    @State private var showingInsights: Bool = false

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Demo selector
                    demoSelector

                    // Current demo content
                    demoContent

                    // Feature highlights
                    featureHighlights
                }
                .padding()
            }
            .navigationTitle("Feature Demo")
#if os(iOS) || os(tvOS) || os(visionOS)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingInsights.toggle()
                    } label: {
                        Label("Insights", systemImage: "lightbulb.fill")
                    }
                }
            }
#endif
            .sheet(isPresented: $showingInsights) {
                NavigationStack {
                    ClinicalInsightsView(assessment: currentAssessment)
#if os(iOS) || os(tvOS) || os(visionOS)
                        .toolbar {
                            ToolbarItem(placement: .navigationBarTrailing) {
                                Button("Done") { showingInsights = false }
                            }
                        }
#endif
                }
            }
        }
    }

    // MARK: - Demo Selector

    private var demoSelector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Select Demo Scenario")
                .font(.headline)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(DemoType.allCases, id: \.self) { demo in
                        demoCard(demo)
                    }
                }
            }
        }
    }

    private func demoCard(_ demo: DemoType) -> some View {
        Button {
            selectedDemo = demo
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: demo.icon)
                        .font(.title2)
                    Spacer()
                    if selectedDemo == demo {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }

                Text(demo.title)
                    .font(.subheadline)
                    .bold()
                    .multilineTextAlignment(.leading)

                Text(demo.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            .padding()
            .frame(width: 200, height: 140, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selectedDemo == demo ? Color.blue.opacity(0.1) : Color.gray.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selectedDemo == demo ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Demo Content

    private var demoContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(selectedDemo.title)
                .font(.title2)
                .bold()

            switch selectedDemo {
            case .athleteProgress:
                athleteProgressDemo
            case .injuryRecovery:
                injuryRecoveryDemo
            case .bilateralComparison:
                bilateralComparisonDemo
            case .consistencyAnalysis:
                consistencyAnalysisDemo
            case .explosiveVsEndurance:
                explosiveVsEnduranceDemo
            }
        }
        .padding()
        .background(Color.gray.opacity(0.05))
        .cornerRadius(16)
    }

    // MARK: - Demo Scenarios

    private var athleteProgressDemo: some View {
        let tests = generateAthleteProgressTests()

        return VStack(spacing: 16) {
            Text("8-Week Athlete Training Progress")
                .font(.headline)

            // Progress trend
            Chart {
                ForEach(tests, id: \.id) { test in
                    LineMark(
                        x: .value("Week", test.date),
                        y: .value("Peak (N)", test.result.peak)
                    )
                    .foregroundStyle(.blue)
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("Week", test.date),
                        y: .value("Peak (N)", test.result.peak)
                    )
                    .foregroundStyle(.blue)
                }
            }
            .frame(height: 200)
            .chartYAxisLabel("Peak Force (N)")

            // Summary stats
            progressSummaryCards(tests: tests)

            NavigationLink {
                MultiTestComparisonView(tests: tests)
            } label: {
                Label("View Detailed Comparison", systemImage: "chart.bar.xaxis")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var injuryRecoveryDemo: some View {
        let tests = generateInjuryRecoveryTests()

        return VStack(spacing: 16) {
            Text("Post-ACL Surgery Recovery (12 Weeks)")
                .font(.headline)

            // Recovery curve
            Chart {
                ForEach(tests, id: \.id) { test in
                    LineMark(
                        x: .value("Week", test.date),
                        y: .value("Recovery %", (test.result.peak / 2.5) * 100)
                    )
                    .foregroundStyle(.green)
                    .interpolationMethod(.catmullRom)

                    AreaMark(
                        x: .value("Week", test.date),
                        y: .value("Recovery %", (test.result.peak / 2.5) * 100)
                    )
                    .foregroundStyle(.green.opacity(0.2))
                }

                // Target line at 90%
                RuleMark(y: .value("Target", 90))
                    .foregroundStyle(.red)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 5]))
                    .annotation(position: .top, alignment: .trailing) {
                        Text("RTP Target (90%)")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
            }
            .frame(height: 200)
            .chartYAxisLabel("% of Baseline")

            // Return to play readiness
            let current = tests.last!.result
            let baseline = TestResult(t0Ms: 0, tPeakMs: 500, peak: 2.5, timeToPeakMs: 500, impulse: 4.0, rfd: 8.0, fatigueIndex: 0.85)

            let rtpAssessment = ClinicalDecisionSupport().assessReturnToPlay(
                current: current,
                healthyBaseline: baseline,
                contralateral: nil,
                normatives: .adultQuadriceps
            )

            if let rtp = rtpAssessment.returnToPlayReadiness {
                returnToPlayMiniCard(rtp)
            }
        }
    }

    private var bilateralComparisonDemo: some View {
        let (leftTests, rightTests) = generateBilateralTests()

        return VStack(spacing: 16) {
            Text("Left vs Right Quadriceps Comparison")
                .font(.headline)

            // Bilateral chart
            Chart {
                ForEach(leftTests, id: \.id) { test in
                    LineMark(
                        x: .value("Week", test.date),
                        y: .value("Peak (N)", test.result.peak)
                    )
                    .foregroundStyle(by: .value("Side", "Left"))
                }

                ForEach(rightTests, id: \.id) { test in
                    LineMark(
                        x: .value("Week", test.date),
                        y: .value("Peak (N)", test.result.peak)
                    )
                    .foregroundStyle(by: .value("Side", "Right"))
                }
            }
            .chartForegroundStyleScale([
                "Left": .blue,
                "Right": .red
            ])
            .frame(height: 200)
            .chartYAxisLabel("Peak Force (N)")

            // Asymmetry analysis
            let leftPeak = leftTests.last!.result.peak
            let rightPeak = rightTests.last!.result.peak
            let asymmetry = abs(leftPeak - rightPeak) / max(leftPeak, rightPeak) * 100

            asymmetryCard(asymmetry: asymmetry, leftPeak: leftPeak, rightPeak: rightPeak)
        }
    }

    private var consistencyAnalysisDemo: some View {
        let tests = generateConsistencyTests()
        let peaks = tests.map { $0.result.peak }
        let mean = peaks.reduce(0, +) / Double(peaks.count)
        let variance = peaks.map { pow($0 - mean, 2) }.reduce(0, +) / Double(peaks.count)
        let sd = sqrt(variance)
        let cv = (sd / mean) * 100

        return VStack(spacing: 16) {
            Text("Rep-to-Rep Consistency Analysis")
                .font(.headline)

            // Distribution chart
            Chart {
                ForEach(tests.indices, id: \.self) { index in
                    BarMark(
                        x: .value("Rep", "Rep \(index + 1)"),
                        y: .value("Peak", tests[index].result.peak)
                    )
                    .foregroundStyle(
                        abs(tests[index].result.peak - mean) < sd ? Color.green : Color.orange
                    )
                }

                RuleMark(y: .value("Mean", mean))
                    .foregroundStyle(.blue)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 5]))
            }
            .frame(height: 200)
            .chartYAxisLabel("Peak Force (N)")

            // Consistency metrics
            VStack(spacing: 12) {
                HStack(spacing: 20) {
                    statBox(title: "Mean", value: String(format: "%.2f N", mean), color: .blue)
                    statBox(title: "SD", value: String(format: "%.2f", sd), color: .orange)
                    statBox(title: "CV", value: String(format: "%.1f%%", cv), color: cv < 10 ? .green : .red)
                }

                Text(cv < 10 ? "Excellent consistency! ✓" : "Moderate variability - focus on technique")
                    .font(.caption)
                    .foregroundStyle(cv < 10 ? .green : .orange)
            }
            .padding()
            .background(Color.gray.opacity(0.1))
            .cornerRadius(10)
        }
    }

    private var explosiveVsEnduranceDemo: some View {
        let explosiveTest = generateExplosiveTest()
        let enduranceTest = generateEnduranceTest()

        return VStack(spacing: 16) {
            Text("Explosive vs Endurance Profile")
                .font(.headline)

            // Overlay comparison
            Chart {
                ForEach(explosiveTest.samples.filter { $0.timestampMs < 3000 }, id: \.timestampMs) { sample in
                    LineMark(
                        x: .value("Time", sample.timestampMs),
                        y: .value("Force", sample.value)
                    )
                    .foregroundStyle(by: .value("Type", "Explosive"))
                }

                ForEach(enduranceTest.samples.filter { $0.timestampMs < 3000 }, id: \.timestampMs) { sample in
                    LineMark(
                        x: .value("Time", sample.timestampMs),
                        y: .value("Force", sample.value)
                    )
                    .foregroundStyle(by: .value("Type", "Endurance"))
                }
            }
            .chartForegroundStyleScale([
                "Explosive": .red,
                "Endurance": .blue
            ])
            .frame(height: 200)
            .chartYAxisLabel("Force (N)")
            .chartXAxisLabel("Time (ms)")

            // Comparison table
            comparisonTable(explosive: explosiveTest.result, endurance: enduranceTest.result)
        }
    }

    // MARK: - Helper Views

    private func progressSummaryCards(tests: [TestData]) -> some View {
        let first = tests.first!.result
        let last = tests.last!.result
        let peakGain = ((last.peak - first.peak) / first.peak) * 100
        let rfdGain = ((last.rfd - first.rfd) / first.rfd) * 100

        return HStack(spacing: 12) {
            gainCard(title: "Peak Force", gain: peakGain, icon: "arrow.up.right")
            gainCard(title: "RFD", gain: rfdGain, icon: "bolt.fill")
        }
    }

    private func gainCard(title: String, gain: Double, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(.green)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(String(format: "%+.1f%%", gain))
                .font(.title3)
                .bold()
                .foregroundStyle(.green)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.green.opacity(0.1))
        .cornerRadius(10)
    }

    private func returnToPlayMiniCard(_ rtp: ClinicalDecisionSupport.ReturnToPlayStatus) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Return to Play Status")
                    .font(.subheadline)
                    .bold()
                Spacer()
                Text(rtp.stage.label)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(stageColor(rtp.stage).opacity(0.2)))
                    .foregroundStyle(stageColor(rtp.stage))
            }

            ProgressView(value: rtp.percentage, total: 100)
                .tint(stageColor(rtp.stage))

            Text("\(Int(rtp.percentage))% Ready")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
    }

    private func asymmetryCard(asymmetry: Double, leftPeak: Double, rightPeak: Double) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Bilateral Asymmetry")
                    .font(.subheadline)
                    .bold()
                Spacer()
                Text(String(format: "%.1f%%", asymmetry))
                    .font(.title3)
                    .bold()
                    .foregroundStyle(asymmetry < 10 ? .green : asymmetry < 15 ? .orange : .red)
            }

            HStack(spacing: 20) {
                VStack(alignment: .leading) {
                    Text("Left").font(.caption).foregroundStyle(.secondary)
                    Text(String(format: "%.2f N", leftPeak)).font(.subheadline).bold().foregroundStyle(.blue)
                }

                VStack(alignment: .leading) {
                    Text("Right").font(.caption).foregroundStyle(.secondary)
                    Text(String(format: "%.2f N", rightPeak)).font(.subheadline).bold().foregroundStyle(.red)
                }
            }

            Text(asymmetry < 10 ? "Within normal limits ✓" : "Consider addressing asymmetry")
                .font(.caption)
                .foregroundStyle(asymmetry < 10 ? .green : .orange)
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
    }

    private func statBox(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.caption).bold().foregroundStyle(color)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(RoundedRectangle(cornerRadius: 8).fill(color.opacity(0.1)))
    }

    private func comparisonTable(explosive: TestResult, endurance: TestResult) -> some View {
        VStack(spacing: 8) {
            comparisonRow(metric: "Peak Force", exp: String(format: "%.2f N", explosive.peak), end: String(format: "%.2f N", endurance.peak))
            comparisonRow(metric: "Time to Peak", exp: "\(explosive.timeToPeakMs) ms", end: "\(endurance.timeToPeakMs) ms")
            comparisonRow(metric: "RFD", exp: String(format: "%.1f N/s", explosive.rfd), end: String(format: "%.1f N/s", endurance.rfd))
            comparisonRow(metric: "Fatigue Index", exp: String(format: "%.0f%%", explosive.fatigueIndex * 100), end: String(format: "%.0f%%", endurance.fatigueIndex * 100))
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
    }

    private func comparisonRow(metric: String, exp: String, end: String) -> some View {
        HStack {
            Text(metric).font(.caption).frame(width: 100, alignment: .leading)
            Spacer()
            Text(exp).font(.caption).bold().foregroundStyle(.red).frame(width: 80)
            Text(end).font(.caption).bold().foregroundStyle(.blue).frame(width: 80)
        }
    }

    // MARK: - Feature Highlights

    private var featureHighlights: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Available Features")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                featureCard(icon: "chart.xyaxis.line", title: "Interactive Charts", description: "Tap to inspect any data point")
                featureCard(icon: "arrow.up.right.circle", title: "Progress Tracking", description: "Visualize improvement over time")
                featureCard(icon: "waveform.path.ecg", title: "Clinical Insights", description: "AI-powered recommendations")
                featureCard(icon: "square.on.square", title: "Multi-Test Compare", description: "Overlay up to 10 tests")
                featureCard(icon: "chart.bar.fill", title: "Statistical Analysis", description: "Mean, SD, CV, and more")
                featureCard(icon: "figure.walk", title: "Return to Play", description: "Evidence-based criteria")
            }
        }
    }

    private func featureCard(icon: String, title: String, description: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.blue)
            Text(title)
                .font(.caption)
                .bold()
            Text(description)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(10)
    }

    // MARK: - Data Generators

    private func generateAthleteProgressTests() -> [TestData] {
        (0..<8).map { week in
            let basePeak = 2.0 + Double(week) * 0.15
            let samples = generateSamples(peak: basePeak, duration: 5, pattern: .explosive)
            let result = computeResult(samples: samples, threshold: 0.5)
            return TestData(
                id: UUID(),
                date: Date().addingTimeInterval(Double(-week * 7 * 24 * 3600)),
                label: "Week \(8 - week)",
                result: result,
                samples: samples
            )
        }.reversed()
    }

    private func generateInjuryRecoveryTests() -> [TestData] {
        (0..<12).map { week in
            let recovery = 0.5 + Double(week) * 0.15
            let basePeak = min(2.5, recovery * 2.5)
            let samples = generateSamples(peak: basePeak, duration: 5, pattern: .rehabilitation)
            let result = computeResult(samples: samples, threshold: 0.3)
            return TestData(
                id: UUID(),
                date: Date().addingTimeInterval(Double(-week * 7 * 24 * 3600)),
                label: "Week \(12 - week)",
                result: result,
                samples: samples
            )
        }.reversed()
    }

    private func generateBilateralTests() -> ([TestData], [TestData]) {
        let leftTests = (0..<8).map { week in
            let samples = generateSamples(peak: 1.6 + Double(week) * 0.08, duration: 5, pattern: .rehabilitation)
            let result = computeResult(samples: samples, threshold: 0.4)
            return TestData(id: UUID(), date: Date().addingTimeInterval(Double(-week * 7 * 24 * 3600)), label: "L-\(week)", result: result, samples: samples)
        }.reversed()

        let rightTests = (0..<8).map { week in
            let samples = generateSamples(peak: 2.2 + Double(week) * 0.12, duration: 5, pattern: .explosive)
            let result = computeResult(samples: samples, threshold: 0.4)
            return TestData(id: UUID(), date: Date().addingTimeInterval(Double(-week * 7 * 24 * 3600)), label: "R-\(week)", result: result, samples: samples)
        }.reversed()

        return (Array(leftTests), Array(rightTests))
    }

    private func generateConsistencyTests() -> [TestData] {
        (0..<10).map { rep in
            let variation = Double.random(in: -0.15...0.15)
            let samples = generateSamples(peak: 2.0 + variation, duration: 4, pattern: .explosive)
            let result = computeResult(samples: samples, threshold: 0.5)
            return TestData(id: UUID(), date: Date(), label: "Rep \(rep + 1)", result: result, samples: samples)
        }
    }

    private func generateExplosiveTest() -> TestData {
        let samples = generateSamples(peak: 2.5, duration: 3, pattern: .explosive)
        let result = computeResult(samples: samples, threshold: 0.4)
        return TestData(id: UUID(), date: Date(), label: "Explosive", result: result, samples: samples)
    }

    private func generateEnduranceTest() -> TestData {
        let samples = generateSamples(peak: 1.8, duration: 8, pattern: .endurance)
        let result = computeResult(samples: samples, threshold: 0.4)
        return TestData(id: UUID(), date: Date(), label: "Endurance", result: result, samples: samples)
    }

    private func generateSamples(peak: Double, duration: Int, pattern: TestPattern) -> [TimedSample] {
        let sampleRate = 200.0
        let count = Int(sampleRate * Double(duration))
        var samples: [TimedSample] = []

        for i in 0..<count {
            let t = Double(i) / sampleRate
            let value: Double

            switch pattern {
            case .explosive:
                if t < 0.2 {
                    value = peak * (t / 0.2)
                } else {
                    value = max(0, peak * exp(-(t - 0.2) / 0.3))
                }
            case .rehabilitation:
                if t < 1.0 {
                    value = peak * (t / 1.0)
                } else if t < 2.5 {
                    value = peak * (1.0 - 0.15 * (t - 1.0))
                } else {
                    value = max(0, peak * 0.85 * exp(-(t - 2.5) / 1.0))
                }
            case .endurance:
                if t < 1.5 {
                    value = peak * (t / 1.5)
                } else {
                    let decayDenominator = max(Double(duration) - 1.5, 0.1)
                    let decay = 1.0 - ((t - 1.5) / decayDenominator) * 0.3
                    value = max(0, peak * decay)
                }
            }

            samples.append(TimedSample(timestampMs: Int64(t * 1000), value: value))
        }

        return samples
    }

    private func computeResult(samples: [TimedSample], threshold: Double) -> TestResult {
        let t0Sample = samples.first { $0.value >= threshold }
        let t0 = t0Sample?.timestampMs ?? 0
        let peakSample = samples.max(by: { $0.value < $1.value }) ?? samples[0]

        return TestResult(
            t0Ms: t0,
            tPeakMs: peakSample.timestampMs,
            peak: peakSample.value,
            timeToPeakMs: peakSample.timestampMs - t0,
            impulse: calculateImpulse(samples: samples, t0: t0),
            rfd: calculateRFD(samples: samples, t0: t0, tPeak: peakSample.timestampMs),
            fatigueIndex: calculateFatigue(samples: samples, peak: peakSample.value)
        )
    }

    private func calculateImpulse(samples: [TimedSample], t0: Int64) -> Double {
        var impulse = 0.0
        let afterT0 = samples.filter { $0.timestampMs >= t0 }
        for i in 1..<afterT0.count {
            let dt = Double(afterT0[i].timestampMs - afterT0[i-1].timestampMs) / 1000.0
            impulse += (afterT0[i].value + afterT0[i-1].value) * 0.5 * dt
        }
        return impulse
    }

    private func calculateRFD(samples: [TimedSample], t0: Int64, tPeak: Int64) -> Double {
        let rising = samples.filter { $0.timestampMs >= t0 && $0.timestampMs <= tPeak }
        guard rising.count > 1 else { return 0 }
        let dt = Double(tPeak - t0) / 1000.0
        guard dt > 0 else { return 0 }
        return (rising.last!.value - rising.first!.value) / dt
    }

    private func calculateFatigue(samples: [TimedSample], peak: Double) -> Double {
        guard samples.count > 10 else { return 1.0 }
        let tail = samples.suffix(samples.count / 10)
        let tailMean = tail.map(\.value).reduce(0, +) / Double(tail.count)
        return peak > 0 ? tailMean / peak : 1.0
    }

    private var currentAssessment: ClinicalDecisionSupport.ClinicalAssessment {
        let current = generateAthleteProgressTests().last!.result
        return ClinicalDecisionSupport().assessPerformance(
            current: current,
            baseline: nil,
            normatives: .adultQuadriceps,
            asymmetry: nil
        )
    }

    private func stageColor(_ stage: ClinicalDecisionSupport.ReturnToPlayStatus.Stage) -> Color {
        switch stage {
        case .notReady: return .red
        case .beginning: return .orange
        case .progressing: return .yellow
        case .nearReady: return .blue
        case .ready: return .green
        }
    }
}

// MARK: - Supporting Types

enum DemoType: String, CaseIterable {
    case athleteProgress = "Athlete Progress"
    case injuryRecovery = "Injury Recovery"
    case bilateralComparison = "Bilateral Comparison"
    case consistencyAnalysis = "Consistency Analysis"
    case explosiveVsEndurance = "Explosive vs Endurance"

    var title: String { rawValue }

    var icon: String {
        switch self {
        case .athleteProgress: return "figure.run"
        case .injuryRecovery: return "cross.case.fill"
        case .bilateralComparison: return "arrow.left.and.right"
        case .consistencyAnalysis: return "checkmark.circle"
        case .explosiveVsEndurance: return "bolt.fill"
        }
    }

    var description: String {
        switch self {
        case .athleteProgress: return "8-week strength training progression"
        case .injuryRecovery: return "Post-ACL surgery recovery timeline"
        case .bilateralComparison: return "Left vs right limb analysis"
        case .consistencyAnalysis: return "Rep-to-rep variability assessment"
        case .explosiveVsEndurance: return "Power vs endurance profiling"
        }
    }
}

enum TestPattern {
    case explosive
    case rehabilitation
    case endurance
}

// MARK: - Preview

#Preview {
    DemoModeShowcase()
}
