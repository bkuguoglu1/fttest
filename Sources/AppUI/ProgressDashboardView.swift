import SwiftUI
import Charts
import Domain
import StreamKit
import Persistence

/// Longitudinal progress tracking dashboard showing improvement over time
public struct ProgressDashboardView: View {
    @StateObject private var vm: ProgressDashboardViewModel

    public init(stack: CoreDataStack, patientId: UUID, bodyPart: String, side: String) {
        _vm = StateObject(wrappedValue: ProgressDashboardViewModel(
            stack: stack,
            patientId: patientId,
            bodyPart: bodyPart,
            side: side
        ))
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Header with filters
                headerSection

                if vm.isLoading {
                    ProgressView("Loading progress data...")
                        .padding()
                } else if vm.testResults.isEmpty {
                    emptyState
                } else {
                    // Summary cards
                    progressSummaryCards

                    // Trend charts
                    peakForceTrend
                    rfdTrend
                    impulseTrend
                    consistencyAnalysis

                    // Multi-test overlay
                    multiTestOverlay

                    // Session-by-session breakdown
                    sessionBreakdown
                }
            }
            .padding()
        }
        .navigationTitle("Progress Tracking")
        .task {
            await vm.loadData()
        }
    }

    // MARK: - Header Section

    private var headerSection: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading) {
                    Text("\(vm.bodyPart) - \(vm.side)")
                        .font(.title2)
                        .bold()
                    Text("\(vm.testResults.count) tests tracked")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()

                Menu {
                    Picker("Body Part", selection: $vm.bodyPart) {
                        Text("Quadriceps").tag("Quadriceps")
                        Text("Hamstring").tag("Hamstring")
                        Text("Calf").tag("Calf")
                        Text("Hip").tag("Hip")
                    }

                    Picker("Side", selection: $vm.side) {
                        Text("Right").tag("R")
                        Text("Left").tag("L")
                    }
                } label: {
                    Label("Filter", systemImage: "line.3.horizontal.decrease.circle")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.bordered)
            }

            // Time range selector
            Picker("Time Range", selection: $vm.timeRange) {
                Text("All Time").tag(TimeRange.allTime)
                Text("Last 4 Weeks").tag(TimeRange.fourWeeks)
                Text("Last 8 Weeks").tag(TimeRange.eightWeeks)
                Text("Last 12 Weeks").tag(TimeRange.twelveWeeks)
            }
            .pickerStyle(.segmented)
        }
        .padding()
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }

    // MARK: - Summary Cards

    private var progressSummaryCards: some View {
        VStack(spacing: 12) {
            Text("Progress Summary").font(.headline)

            HStack(spacing: 12) {
                progressCard(
                    title: "Peak Force",
                    current: vm.latestMetrics?.peak ?? 0,
                    previous: vm.previousMetrics?.peak ?? 0,
                    unit: "N",
                    icon: "arrow.up.right",
                    color: .blue
                )

                progressCard(
                    title: "RFD",
                    current: vm.latestMetrics?.rfd ?? 0,
                    previous: vm.previousMetrics?.rfd ?? 0,
                    unit: "N/s",
                    icon: "bolt.fill",
                    color: .orange
                )
            }

            HStack(spacing: 12) {
                progressCard(
                    title: "Impulse",
                    current: vm.latestMetrics?.impulse ?? 0,
                    previous: vm.previousMetrics?.impulse ?? 0,
                    unit: "N·s",
                    icon: "waveform",
                    color: .purple
                )

                progressCard(
                    title: "Consistency",
                    current: vm.consistencyScore,
                    previous: nil,
                    unit: "%",
                    icon: "checkmark.circle.fill",
                    color: .green
                )
            }
        }
    }

    private func progressCard(
        title: String,
        current: Double,
        previous: Double?,
        unit: String,
        icon: String,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }

            Text(String(format: "%.1f", current) + " \(unit)")
                .font(.title3)
                .bold()

            if let prev = previous, prev > 0 {
                let change = ((current - prev) / prev) * 100
                HStack(spacing: 4) {
                    Image(systemName: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.caption2)
                    Text(String(format: "%+.1f%%", change))
                        .font(.caption)
                }
                .foregroundStyle(change >= 0 ? .green : .red)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(color.opacity(0.1)))
    }

    // MARK: - Trend Charts

    private var peakForceTrend: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Peak Force Trend").font(.headline)
                Spacer()
                trendIndicator(for: vm.peakTrendDirection)
            }

            Chart {
                ForEach(vm.testResults, id: \.test.id) { result in
                    // Line
                    LineMark(
                        x: .value("Date", result.test.startedAt),
                        y: .value("Peak (N)", result.metrics.peak)
                    )
                    .foregroundStyle(.blue)
                    .interpolationMethod(.catmullRom)

                    // Points
                    PointMark(
                        x: .value("Date", result.test.startedAt),
                        y: .value("Peak (N)", result.metrics.peak)
                    )
                    .foregroundStyle(.blue)

                    // Area
                    AreaMark(
                        x: .value("Date", result.test.startedAt),
                        y: .value("Peak (N)", result.metrics.peak)
                    )
                    .foregroundStyle(.blue.opacity(0.1))
                }

                // Trend line
                if let trendLine = vm.peakTrendLine {
                    ForEach(trendLine, id: \.date) { point in
                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Trend", point.value)
                        )
                        .foregroundStyle(.green)
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 5]))
                    }
                }

                // Mean line
                RuleMark(y: .value("Mean", vm.meanPeak))
                    .foregroundStyle(.gray.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .annotation(position: .top, alignment: .trailing) {
                        Text("Mean: \(String(format: "%.1f N", vm.meanPeak))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
            }
            .frame(height: 180)
            .chartYAxisLabel("Force (N)")
        }
        .padding()
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }

    private var rfdTrend: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("RFD Trend").font(.headline)
                Spacer()
                trendIndicator(for: vm.rfdTrendDirection)
            }

            Chart {
                ForEach(vm.testResults, id: \.test.id) { result in
                    LineMark(
                        x: .value("Date", result.test.startedAt),
                        y: .value("RFD", result.metrics.rfd)
                    )
                    .foregroundStyle(.orange)
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("Date", result.test.startedAt),
                        y: .value("RFD", result.metrics.rfd)
                    )
                    .foregroundStyle(.orange)
                }

                if let trendLine = vm.rfdTrendLine {
                    ForEach(trendLine, id: \.date) { point in
                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Trend", point.value)
                        )
                        .foregroundStyle(.green)
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 5]))
                    }
                }
            }
            .frame(height: 160)
            .chartYAxisLabel("RFD (N/s)")
        }
        .padding()
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }

    private var impulseTrend: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Impulse Trend").font(.headline)
                Spacer()
                trendIndicator(for: vm.impulseTrendDirection)
            }

            Chart {
                ForEach(vm.testResults, id: \.test.id) { result in
                    LineMark(
                        x: .value("Date", result.test.startedAt),
                        y: .value("Impulse", result.metrics.impulse)
                    )
                    .foregroundStyle(.purple)
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("Date", result.test.startedAt),
                        y: .value("Impulse", result.metrics.impulse)
                    )
                    .foregroundStyle(.purple)
                }
            }
            .frame(height: 160)
            .chartYAxisLabel("Impulse (N·s)")
        }
        .padding()
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }

    // MARK: - Consistency Analysis

    private var consistencyAnalysis: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Rep-to-Rep Consistency").font(.headline)

            HStack(spacing: 20) {
                VStack(alignment: .leading) {
                    Text("Coefficient of Variation").font(.caption).foregroundStyle(.secondary)
                    Text(String(format: "%.1f%%", vm.coefficientOfVariation))
                        .font(.title3)
                        .bold()
                        .foregroundStyle(consistencyColor(vm.coefficientOfVariation))
                }

                Spacer()

                VStack(alignment: .trailing) {
                    Text("Consistency Score").font(.caption).foregroundStyle(.secondary)
                    Text(String(format: "%.0f/100", vm.consistencyScore))
                        .font(.title3)
                        .bold()
                        .foregroundStyle(consistencyColor(100 - vm.coefficientOfVariation))
                }
            }

            // CV interpretation
            HStack {
                Image(systemName: consistencyIcon(vm.coefficientOfVariation))
                    .foregroundStyle(consistencyColor(vm.coefficientOfVariation))
                Text(consistencyInterpretation(vm.coefficientOfVariation))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }

    // MARK: - Multi-Test Overlay

    private var multiTestOverlay: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Last 5 Tests Comparison").font(.headline)

            Chart {
                ForEach(vm.recentTests.prefix(5), id: \.test.id) { result in
                    let alignedSamples = alignToT0(samples: result.samples, t0: result.metrics.t0Ms)

                    ForEach(alignedSamples, id: \.timestampMs) { sample in
                        LineMark(
                            x: .value("Time (ms)", sample.timestampMs),
                            y: .value("Force (N)", sample.value)
                        )
                        .foregroundStyle(by: .value("Test", result.test.startedAt.formatted(date: .abbreviated, time: .omitted)))
                    }
                }
            }
            .frame(height: 200)
            .chartYAxisLabel("Force (N)")
            .chartXAxisLabel("Time from T0 (ms)")
            .chartLegend(position: .bottom, spacing: 4)

            Text("All tests aligned at threshold crossing for comparison")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }

    // MARK: - Session Breakdown

    private var sessionBreakdown: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Session Details").font(.headline)

            ForEach(vm.sessionSummaries.prefix(10)) { summary in
                sessionCard(summary)
            }
        }
    }

    private func sessionCard(_ summary: SessionSummary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(summary.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.subheadline)
                    .bold()
                Spacer()
                Text("\(summary.testCount) tests")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 16) {
                metricPill("Peak: \(String(format: "%.1f N", summary.avgPeak))", color: .blue)
                metricPill("RFD: \(String(format: "%.1f", summary.avgRFD))", color: .orange)
                metricPill("Impulse: \(String(format: "%.1f", summary.avgImpulse))", color: .purple)
            }

            if let change = summary.changeFromPrevious {
                HStack {
                    Image(systemName: change >= 0 ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                        .foregroundStyle(change >= 0 ? .green : .red)
                    Text(String(format: "%+.1f%% from previous session", change))
                        .font(.caption)
                }
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.gray.opacity(0.05)))
    }

    private func metricPill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(color.opacity(0.2)))
            .foregroundStyle(color)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 60))
                .foregroundStyle(.gray)
            Text("No Tests Yet")
                .font(.title3)
                .bold()
            Text("Complete some tests to see your progress")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(40)
    }

    // MARK: - Helper Views

    private func trendIndicator(for direction: TrendDirection) -> some View {
        HStack(spacing: 4) {
            Image(systemName: direction.icon)
            Text(direction.label)
        }
        .font(.caption)
        .foregroundStyle(direction.color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(direction.color.opacity(0.2)))
    }

    private func consistencyColor(_ cv: Double) -> Color {
        if cv < 10 { return .green }
        if cv < 20 { return .orange }
        return .red
    }

    private func consistencyIcon(_ cv: Double) -> String {
        if cv < 10 { return "checkmark.circle.fill" }
        if cv < 20 { return "exclamationmark.triangle.fill" }
        return "xmark.circle.fill"
    }

    private func consistencyInterpretation(_ cv: Double) -> String {
        if cv < 10 { return "Excellent consistency across tests" }
        if cv < 20 { return "Moderate variability, room for improvement" }
        return "High variability, focus on technique consistency"
    }

    private func alignToT0(samples: [TimedSample], t0: Int64) -> [TimedSample] {
        samples
            .filter { $0.timestampMs >= t0 }
            .map { TimedSample(timestampMs: $0.timestampMs - t0, value: $0.value) }
    }
}

// MARK: - View Model

@MainActor
class ProgressDashboardViewModel: ObservableObject {
    @Published var testResults: [TestResultData] = []
    @Published var isLoading = false
    @Published var bodyPart: String {
        didSet { Task { await loadData() } }
    }
    @Published var side: String {
        didSet { Task { await loadData() } }
    }
    @Published var timeRange: TimeRange = .allTime {
        didSet { Task { await loadData() } }
    }

    private let stack: CoreDataStack
    private let patientId: UUID

    init(stack: CoreDataStack, patientId: UUID, bodyPart: String, side: String) {
        self.stack = stack
        self.patientId = patientId
        self.bodyPart = bodyPart
        self.side = side
    }

    var latestMetrics: TestResult? {
        testResults.last?.metrics
    }

    var previousMetrics: TestResult? {
        testResults.count > 1 ? testResults[testResults.count - 2].metrics : nil
    }

    var recentTests: [TestResultData] {
        Array(testResults.suffix(5))
    }

    var meanPeak: Double {
        guard !testResults.isEmpty else { return 0 }
        return testResults.map(\.metrics.peak).reduce(0, +) / Double(testResults.count)
    }

    var coefficientOfVariation: Double {
        guard testResults.count > 1 else { return 0 }
        let peaks = testResults.map(\.metrics.peak)
        let mean = peaks.reduce(0, +) / Double(peaks.count)
        let variance = peaks.map { pow($0 - mean, 2) }.reduce(0, +) / Double(peaks.count)
        let sd = sqrt(variance)
        return (sd / mean) * 100
    }

    var consistencyScore: Double {
        max(0, 100 - coefficientOfVariation)
    }

    var peakTrendDirection: TrendDirection {
        calculateTrendDirection(values: testResults.map(\.metrics.peak))
    }

    var rfdTrendDirection: TrendDirection {
        calculateTrendDirection(values: testResults.map(\.metrics.rfd))
    }

    var impulseTrendDirection: TrendDirection {
        calculateTrendDirection(values: testResults.map(\.metrics.impulse))
    }

    var peakTrendLine: [TrendPoint]? {
        calculateTrendLine(
            dates: testResults.map(\.test.startedAt),
            values: testResults.map(\.metrics.peak)
        )
    }

    var rfdTrendLine: [TrendPoint]? {
        calculateTrendLine(
            dates: testResults.map(\.test.startedAt),
            values: testResults.map(\.metrics.rfd)
        )
    }

    var sessionSummaries: [SessionSummary] {
        // Group by date and calculate averages
        let grouped = Dictionary(grouping: testResults) { result in
            Calendar.current.startOfDay(for: result.test.startedAt)
        }

        return grouped.map { date, results in
            let avgPeak = results.map(\.metrics.peak).reduce(0, +) / Double(results.count)
            let avgRFD = results.map(\.metrics.rfd).reduce(0, +) / Double(results.count)
            let avgImpulse = results.map(\.metrics.impulse).reduce(0, +) / Double(results.count)

            return SessionSummary(
                date: date,
                testCount: results.count,
                avgPeak: avgPeak,
                avgRFD: avgRFD,
                avgImpulse: avgImpulse,
                changeFromPrevious: nil
            )
        }
        .sorted { $0.date > $1.date }
    }

    func loadData() async {
        isLoading = true
        defer { isLoading = false }

        // TODO: Load from CoreData
        // For now, generate sample data
        testResults = generateSampleData()
    }

    private func generateSampleData() -> [TestResultData] {
        // Placeholder - replace with actual data loading
        []
    }

    private func calculateTrendDirection(values: [Double]) -> TrendDirection {
        guard values.count > 1 else { return .stable }

        let firstHalf = Array(values.prefix(values.count / 2))
        let secondHalf = Array(values.suffix(values.count / 2))

        let firstMean = firstHalf.reduce(0, +) / Double(firstHalf.count)
        let secondMean = secondHalf.reduce(0, +) / Double(secondHalf.count)

        let change = ((secondMean - firstMean) / firstMean) * 100

        if change > 5 { return .improving }
        if change < -5 { return .declining }
        return .stable
    }

    private func calculateTrendLine(dates: [Date], values: [Double]) -> [TrendPoint]? {
        guard dates.count > 1, dates.count == values.count else { return nil }

        // Simple linear regression
        let n = Double(dates.count)
        let x = dates.enumerated().map { Double($0.offset) }
        let y = values

        let sumX = x.reduce(0, +)
        let sumY = y.reduce(0, +)
        let sumXY = zip(x, y).map(*).reduce(0, +)
        let sumX2 = x.map { $0 * $0 }.reduce(0, +)

        let slope = (n * sumXY - sumX * sumY) / (n * sumX2 - sumX * sumX)
        let intercept = (sumY - slope * sumX) / n

        return dates.enumerated().map { index, date in
            TrendPoint(date: date, value: slope * Double(index) + intercept)
        }
    }
}

// MARK: - Supporting Types

struct TestResultData {
    let test: Test
    let metrics: TestResult
    let samples: [TimedSample]
}

struct TrendPoint {
    let date: Date
    let value: Double
}

enum TrendDirection {
    case improving
    case declining
    case stable

    var icon: String {
        switch self {
        case .improving: return "arrow.up.right"
        case .declining: return "arrow.down.right"
        case .stable: return "arrow.right"
        }
    }

    var label: String {
        switch self {
        case .improving: return "Improving"
        case .declining: return "Declining"
        case .stable: return "Stable"
        }
    }

    var color: Color {
        switch self {
        case .improving: return .green
        case .declining: return .red
        case .stable: return .orange
        }
    }
}

struct SessionSummary: Identifiable {
    let id = UUID()
    let date: Date
    let testCount: Int
    let avgPeak: Double
    let avgRFD: Double
    let avgImpulse: Double
    let changeFromPrevious: Double?
}

enum TimeRange {
    case allTime
    case fourWeeks
    case eightWeeks
    case twelveWeeks
}

// MARK: - Preview

#Preview {
    NavigationStack {
        ProgressDashboardView(
            stack: CoreDataStack(kind: .inMemory),
            patientId: UUID(),
            bodyPart: "Quadriceps",
            side: "R"
        )
    }
}
