import Foundation

public struct TimedSample: Sendable, Equatable {
    public let timestampMs: Int64
    public let value: Double
    public init(timestampMs: Int64, value: Double) {
        self.timestampMs = timestampMs
        self.value = value
    }
}

public struct RingBuffer {
    private var timestampsMs: [Int64]
    private var values: [Double]
    private var capacity: Int
    private var head: Int
    private var count: Int

    public init(capacity: Int) {
        precondition(capacity > 0)
        self.capacity = capacity
        self.timestampsMs = Array(repeating: 0, count: capacity)
        self.values = Array(repeating: 0, count: capacity)
        self.head = 0
        self.count = 0
    }

    public mutating func append(timestampMs: Int64, value: Double) {
        timestampsMs[head] = timestampMs
        values[head] = value
        head = (head + 1) % capacity
        count = min(count + 1, capacity)
    }

    public func toArrayNewestLast() -> [TimedSample] {
        guard count > 0 else { return [] }
        var result: [TimedSample] = []
        result.reserveCapacity(count)
        let start = (head - count + capacity) % capacity
        for i in 0..<count {
            let idx = (start + i) % capacity
            result.append(TimedSample(timestampMs: timestampsMs[idx], value: values[idx]))
        }
        return result
    }
}
