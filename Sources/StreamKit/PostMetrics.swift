import Foundation

// Re-export TestResult from Domain for backwards compatibility
@_exported import struct Domain.TestResult

// Trapezoidal integration for impulse (area under curve) relative to baseline 0 after t0
public func impulseTrapezoidal(samples: [TimedSample], from t0Ms: Int64) -> Double {
    var area: Double = 0
    var last: TimedSample? = nil
    for s in samples where s.timestampMs >= t0Ms {
        if let l = last {
            let dt = Double(s.timestampMs - l.timestampMs) / 1000.0
            area += (l.value + s.value) * 0.5 * dt
        }
        last = s
    }
    return area
}

// Robust slope via Theil–Sen estimator between (t0, peak region)
public func robustSlopeTheilSen(samples: [TimedSample], from t0Ms: Int64, to tPeakMs: Int64) -> Double {
    let xs = samples.filter { $0.timestampMs >= t0Ms && $0.timestampMs <= tPeakMs }
    guard xs.count >= 2 else { return 0 }
    var slopes: [Double] = []
    for i in 0..<(xs.count - 1) {
        for j in (i+1)..<xs.count {
            let dt = Double(xs[j].timestampMs - xs[i].timestampMs) / 1000.0
            if dt > 0 {
                let dy = xs[j].value - xs[i].value
                slopes.append(dy / dt)
            }
        }
    }
    guard !slopes.isEmpty else { return 0 }
    slopes.sort()
    return slopes[slopes.count / 2]
}

public func computePostTestMetrics(samples: [TimedSample], t0Ms: Int64) -> TestResult {
    let after = samples.filter { $0.timestampMs >= t0Ms }
    let peakSample = after.max(by: { $0.value < $1.value }) ?? TimedSample(timestampMs: t0Ms, value: 0)
    let peak = peakSample.value
    let tPeak = peakSample.timestampMs
    let ttp = max(0, tPeak - t0Ms)
    let imp = impulseTrapezoidal(samples: after, from: t0Ms)
    let rfd = robustSlopeTheilSen(samples: after, from: t0Ms, to: tPeak)
    // Simple fatigue index: ratio of mean last 10% to peak
    let count = after.count
    let tailCount = max(1, count / 10)
    let tailMean = after.suffix(tailCount).map { $0.value }.reduce(0, +) / Double(tailCount)
    let fatigue = peak == 0 ? 0 : max(0, min(1, tailMean / peak))
    return TestResult(t0Ms: t0Ms, tPeakMs: tPeak, peak: peak, timeToPeakMs: ttp, impulse: imp, rfd: rfd, fatigueIndex: fatigue)
}
