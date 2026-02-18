import Foundation
import DeviceKit
import StreamKit
import Domain
import Persistence

@MainActor
public final class LiveTestViewModel: ObservableObject {
    private let device: DeviceManaging
    private var ring = RingBuffer(capacity: 300) // ~10–15s assuming 20–30 ms cadence
    private var allSamples: [TimedSample] = []
    private var thresholdTracker = ThresholdTracker()

    @Published public private(set) var instantaneousForce: Double = 0
    @Published public private(set) var peak: Double = 0
    @Published public private(set) var runtimeMs: Int64 = 0
    @Published public private(set) var threshold: Double
    @Published public private(set) var result: TestResult?

    public init(device: DeviceManaging, initialThreshold: Double = 0.5, sampleRateHz: Double = 200, units: String = "N", side: String = "R") {
        self.device = device
        self.threshold = initialThreshold
        thresholdTracker.arm(threshold: threshold)
        Task {
            await device.startScan()
            await listen()
        }
    }

    deinit {
        let device = self.device
        Task {
            await device.stopScan()
        }
    }

    public func setThreshold(_ value: Double) {
        threshold = value
        thresholdTracker.arm(threshold: value)
    }

    public func arm() { thresholdTracker.arm(threshold: threshold) }
    public func start() {
        Task { await device.startScan() }
    }
    public func end() {
        Task { await device.stopScan() }
    }
    public func tare() {}

    private func listen() async {
        for await pkt in device.packets {
            let ts = Int64(pkt.timestampMs)
            let valueN = Double(pkt.force_mN) / 1000.0
            ring.append(timestampMs: ts, value: valueN)
            allSamples.append(TimedSample(timestampMs: ts, value: valueN))
            instantaneousForce = valueN
            // threshold tracking and live metrics
            if let last = ring.toArrayNewestLast().last { thresholdTracker.update(sample: last) }
            let live = computeLiveMetrics(buffer: ring, thresholdState: thresholdTracker.state)
            peak = live.peak
            runtimeMs = live.runtimeMs
        }
    }

    public func samplesWindow() -> [TimedSample] { ring.toArrayNewestLast() }
    public func t0Marker() -> Int64? { if case let .crossed(t0) = thresholdTracker.state { return t0 } else { return nil } }

    public func endTestAndComputeResult() {
        guard let t0 = t0Marker() else { return }
        let samples = allSamples.sorted { $0.timestampMs < $1.timestampMs }
        self.result = computePostTestMetrics(samples: samples, t0Ms: t0)
    }

    public func persistSamples(to testId: Identifier, using stack: CoreDataStack, sampleRateHz: Double) async throws {
        guard !allSamples.isEmpty else { return }
        let samples = allSamples.sorted { $0.timestampMs < $1.timestampMs }
        let start = samples.first!.timestampMs
        let forces_mN: [Int32] = samples.map { Int32(($0.value * 1000.0).rounded()) }
        let first = forces_mN.first ?? 0
        let deltas: [Int32] = Array(forces_mN.dropFirst().map { Int32($0 - first) })
        let batch = SampleBatch(testId: testId, startTimeMs: start, sampleRateHz: sampleRateHz, firstForce_mN: first, deltaForces_mN: deltas)
        let testsRepo = TestsCoreDataRepository(stack: stack)
        try await testsRepo.append(samples: batch, to: testId)
    }
}
