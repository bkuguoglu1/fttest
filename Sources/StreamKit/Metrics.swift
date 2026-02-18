import Foundation

public struct LiveMetrics: Sendable, Equatable {
    public let peak: Double
    public let runtimeMs: Int64
}

public enum ThresholdState: Equatable {
    case idle
    case armed(threshold: Double)
    case crossed(t0Ms: Int64)
}

public struct ThresholdTracker {
    private(set) public var state: ThresholdState = .idle

    public init() {}

    public mutating func arm(threshold: Double) {
        state = .armed(threshold: threshold)
    }

    public mutating func update(sample: TimedSample) {
        switch state {
        case .idle: break
        case .armed(let th):
            if sample.value >= th {
                state = .crossed(t0Ms: sample.timestampMs)
            }
        case .crossed: break
        }
    }
}

public func computeLiveMetrics(buffer: RingBuffer, thresholdState: ThresholdState) -> LiveMetrics {
    let samples = buffer.toArrayNewestLast()
    let peak = samples.map { $0.value }.max() ?? 0
    let runtimeMs: Int64
    switch thresholdState {
    case .crossed(let t0):
        let now = samples.last?.timestampMs ?? t0
        runtimeMs = max(0, now - t0)
    default:
        runtimeMs = 0
    }
    return LiveMetrics(peak: peak, runtimeMs: runtimeMs)
}
