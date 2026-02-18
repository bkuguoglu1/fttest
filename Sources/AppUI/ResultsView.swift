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

public struct ResultsView: View {
    public let result: TestResult
    public let samples: [TimedSample]
    @State private var xDomain: ClosedRange<Int64>?

    public init(result: TestResult, samples: [TimedSample]) {
        self.result = result
        self.samples = samples
        if let first = samples.first?.timestampMs, let last = samples.last?.timestampMs { _xDomain = State(initialValue: first...last) }
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                tiles
                LiveForceChart(
                    samples: samples,
                    t0Ms: result.t0Ms,
                    tPeakMs: result.tPeakMs,
                    tEndMs: nil,
                    threshold: 0
                )
                .chartXScale(domain: (xDomain ?? defaultDomain))
                .gesture(DragGesture(minimumDistance: 0).onChanged { _ in })
                .gesture(MagnificationGesture().onChanged { scale in
                    guard let dom = xDomain else { return }
                    let mid = (dom.lowerBound + dom.upperBound) / 2
                    let half = Int64(Double(dom.upperBound - dom.lowerBound) / Double(scale))
                    xDomain = (mid - half)...(mid + half)
                })

                // Cumulative impulse mini-chart
                VStack(alignment: .leading) {
                    Text("Cumulative Impulse").font(.subheadline).foregroundStyle(.secondary)
                    Chart(cumulativeImpulseSeries(samples: samples), id: \.timestampMs) { s in
                        LineMark(x: .value("t", s.timestampMs), y: .value("Impulse (N·s)", s.value))
                    }
                    .frame(height: 120)
                }

                HStack {
                    Button("Share PDF") { shareReportPDF() }
                    Button("Share CSV") { shareCSV() }
                }
            }
            .padding()
        }
        .navigationTitle("Results")
    }

    private var defaultDomain: ClosedRange<Int64> {
        let start = samples.first?.timestampMs ?? 0
        let end = samples.last?.timestampMs ?? start
        return start...end
    }

    private var tiles: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                metricTile("Peak", String(format: "%.2f N", result.peak))
                metricTile("Runtime", String(format: "%.2f s", Double(result.tPeakMs - result.t0Ms)/1000.0))
            }
            HStack {
                metricTile("TTP", String(format: "%lld ms", result.timeToPeakMs))
                metricTile("RFD", String(format: "%.2f N/s", result.rfd))
            }
            HStack {
                metricTile("Impulse", String(format: "%.2f N·s", result.impulse))
                metricTile("Fatigue", String(format: "%.0f%%", result.fatigueIndex * 100))
            }
        }
    }

    private func metricTile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3).bold()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.gray.opacity(0.1)))
    }
}

#Preview {
    let samples = [TimedSample(timestampMs: 0, value: 0), TimedSample(timestampMs: 10, value: 1)]
    let res = TestResult(t0Ms: 0, tPeakMs: 10, peak: 1, timeToPeakMs: 10, impulse: 0.5, rfd: 0.1, fatigueIndex: 0.8)
    NavigationStack { ResultsView(result: res, samples: samples) }
}

private extension ResultsView {
    func cumulativeImpulseSeries(samples: [TimedSample]) -> [TimedSample] {
        guard samples.count > 1 else { return samples.map { TimedSample(timestampMs: $0.timestampMs, value: 0) } }
        var out: [TimedSample] = []
        var acc: Double = 0
        for i in 1..<samples.count {
            let dt = Double(samples[i].timestampMs - samples[i-1].timestampMs) / 1000.0
            // trapezoid between i-1 and i
            let area = 0.5 * (samples[i-1].value + samples[i].value) * dt
            acc += area
            out.append(TimedSample(timestampMs: samples[i].timestampMs, value: acc))
        }
        // include the first point at 0
        if let firstTs = samples.first?.timestampMs {
            out.insert(TimedSample(timestampMs: firstTs, value: 0), at: 0)
        }
        return out
    }

#if canImport(UIKit)
    func shareReportPDF() {
        let generator = PDFReportGenerator()
        let device = Device(name: "FET-Dev")
        let branding = ReportBranding(clinicName: "Your Clinic")
        let ctx = ReportContext(patient: "John Doe", sessionDate: Date(), device: device, calibration: nil, result: result, samples: samples)
        let pdfData = (try? generator.generatePDF(context: ctx, branding: branding, chartImage: nil)) ?? Data()
        presentShare(data: pdfData, fileName: "FET_Report.pdf")
    }

    func shareCSV() {
        let exporter = CSVExporter()
        let data = exporter.makeCSV(samples: samples, summary: result)
        presentShare(data: data, fileName: "FET_Samples.csv")
    }

    func presentShare(data: Data, fileName: String) {
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(fileName)
        try? data.write(to: tmp)
        let av = UIActivityViewController(activityItems: [tmp], applicationActivities: nil)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.keyWindow?.rootViewController else { return }
        root.present(av, animated: true)
    }
#else
    func shareReportPDF() {}
    func shareCSV() {}
    func presentShare(data: Data, fileName: String) {}
#endif
}
