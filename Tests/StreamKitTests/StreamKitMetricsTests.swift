import XCTest
@testable import StreamKit

final class StreamKitMetricsTests: XCTestCase {
    func loadSamples(url: URL) throws -> [TimedSample] {
        let content = try String(contentsOf: url)
        var samples: [TimedSample] = []
        for line in content.split(separator: "\n") {
            if line.hasPrefix("#") || line.trimmingCharacters(in: .whitespaces).isEmpty { continue }
            let parts = line.split(separator: ",")
            guard parts.count == 2 else { continue }
            let ts = Int64(parts[0]) ?? 0
            let v = Double(parts[1]) ?? 0
            samples.append(TimedSample(timestampMs: ts, value: v))
        }
        return samples
    }

    func testRingBufferAndLiveMetrics() throws {
        var rb = RingBuffer(capacity: 4)
        rb.append(timestampMs: 0, value: 0.1)
        rb.append(timestampMs: 5, value: 0.2)
        rb.append(timestampMs: 10, value: 0.7)
        rb.append(timestampMs: 15, value: 0.6)
        var tracker = ThresholdTracker()
        tracker.arm(threshold: 0.5)
        for s in rb.toArrayNewestLast() { tracker.update(sample: s) }
        let live = computeLiveMetrics(buffer: rb, thresholdState: tracker.state)
        XCTAssertEqual(live.peak, 0.7, accuracy: 1e-6)
        if case let .crossed(t0) = tracker.state {
            XCTAssertEqual(live.runtimeMs, rb.toArrayNewestLast().last!.timestampMs - t0)
        } else {
            XCTFail("Threshold not crossed")
        }
    }

    func testPostTestMetricsAgainstFixture() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/test_signal.csv")
        let samples = try loadSamples(url: url)
        // Arm at 0.5
        var tracker = ThresholdTracker()
        tracker.arm(threshold: 0.5)
        for s in samples { tracker.update(sample: s) }
        guard case let .crossed(t0) = tracker.state else { return XCTFail("no t0") }
        let res = computePostTestMetrics(samples: samples, t0Ms: t0)
        XCTAssertEqual(res.peak, 1.0, accuracy: 1e-9)
        XCTAssertEqual(res.timeToPeakMs, 20 - t0)
        XCTAssertGreaterThan(res.impulse, 0)
        XCTAssertGreaterThan(res.rfd, 0)
        XCTAssertGreaterThanOrEqual(res.fatigueIndex, 0)
        XCTAssertLessThanOrEqual(res.fatigueIndex, 1)
    }
}
