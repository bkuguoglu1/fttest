import SwiftUI
import Charts
import StreamKit

public struct LiveForceChart: View {
    public let samples: [TimedSample]
    public let t0Ms: Int64?
    public let tPeakMs: Int64?
    public let tEndMs: Int64?
    public let threshold: Double
    public var showImpulseFill: Bool = true
    public var showRFDOverlay: Bool = true
    public var showSmoothedOverlay: Bool = false
    public var smoothingWindow: Int = 5

    public init(samples: [TimedSample], t0Ms: Int64?, tPeakMs: Int64?, tEndMs: Int64?, threshold: Double) {
        self.samples = samples
        self.t0Ms = t0Ms
        self.tPeakMs = tPeakMs
        self.tEndMs = tEndMs
        self.threshold = threshold
    }

    public init(
        samples: [TimedSample],
        t0Ms: Int64?,
        tPeakMs: Int64?,
        tEndMs: Int64?,
        threshold: Double,
        showImpulseFill: Bool,
        showRFDOverlay: Bool,
        showSmoothedOverlay: Bool,
        smoothingWindow: Int
    ) {
        self.samples = samples
        self.t0Ms = t0Ms
        self.tPeakMs = tPeakMs
        self.tEndMs = tEndMs
        self.threshold = threshold
        self.showImpulseFill = showImpulseFill
        self.showRFDOverlay = showRFDOverlay
        self.showSmoothedOverlay = showSmoothedOverlay
        self.smoothingWindow = smoothingWindow
    }

    public var body: some View {
        Chart {
            ForEach(samples, id: \.timestampMs) { s in
                LineMark(
                    x: .value("t", s.timestampMs),
                    y: .value("Force (N)", s.value)
                )
            }

            if showSmoothedOverlay {
                let smoothSeries = smooth(samples, window: max(3, smoothingWindow | 1))
                ForEach(smoothSeries, id: \.timestampMs) { s in
                    LineMark(
                        x: .value("t", s.timestampMs),
                        y: .value("Smoothed (N)", s.value)
                    )
                    .foregroundStyle(.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 3]))
                }
            }

            // Threshold line
            RuleMark(y: .value("Threshold", threshold))
                .foregroundStyle(.red.opacity(0.3))

            // t0, peak, end markers
            if let t0 = t0Ms {
                RuleMark(x: .value("t0", t0)).foregroundStyle(.orange).lineStyle(.init(lineWidth: 1, dash: [2,2]))
            }
            if let tp = tPeakMs { RuleMark(x: .value("tPeak", tp)).foregroundStyle(.green) }
            if let te = tEndMs { RuleMark(x: .value("tEnd", te)).foregroundStyle(.gray) }

            // Impulse shading between t0 and tEnd
            if showImpulseFill, let t0 = t0Ms, let te = tEndMs {
                ForEach(samples, id: \.timestampMs) { s in
                    if s.timestampMs >= t0 && s.timestampMs <= te {
                        AreaMark(
                            x: .value("t", s.timestampMs),
                            y: .value("Force (N)", s.value)
                        )
                        .foregroundStyle(.blue.opacity(0.1))
                    }
                }
            }

            // RFD overlay from t0 to tPeak as a simple connecting line
            if showRFDOverlay, let t0 = t0Ms, let tp = tPeakMs {
                if let s0 = samples.first(where: { $0.timestampMs == t0 }),
                   let sp = samples.first(where: { $0.timestampMs == tp }) {
                    LineMark(
                        x: .value("t", s0.timestampMs),
                        y: .value("Force (N)", s0.value)
                    )
                    .foregroundStyle(.purple)
                    LineMark(
                        x: .value("t", sp.timestampMs),
                        y: .value("Force (N)", sp.value)
                    )
                    .foregroundStyle(.purple)
                }
            }
        }
        .chartXAxisLabel("Time (ms)")
        .chartYAxisLabel("Force (N)")
        .frame(height: 220)
    }

    private func smooth(_ series: [TimedSample], window: Int) -> [TimedSample] {
        let w = max(3, window | 1) // ensure odd
        guard series.count > w else { return series }
        let half = w / 2
        var out: [TimedSample] = []
        out.reserveCapacity(series.count)
        for i in 0..<series.count {
            let lo = max(0, i - half)
            let hi = min(series.count - 1, i + half)
            let slice = series[lo...hi]
            let avg = slice.map { $0.value }.reduce(0, +) / Double(slice.count)
            out.append(TimedSample(timestampMs: series[i].timestampMs, value: avg))
        }
        return out
    }
}
