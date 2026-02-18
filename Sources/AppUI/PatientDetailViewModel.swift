import Foundation
import Domain
import Persistence
import StreamKit

@MainActor
public final class PatientDetailViewModel: ObservableObject {
    private let sessionsRepo: SessionsRepository
    private let testsRepo: TestsRepository

    public let patient: Patient
    @Published public private(set) var sessions: [Session] = []
    @Published public private(set) var testsBySession: [Identifier: [Test]] = [:]
    public struct TestItem: Identifiable, Sendable {
        public let id: Identifier
        public let test: Test
        public let samples: [TimedSample]
        public let result: TestResult
    }
    public struct SideGroup: Identifiable, Sendable {
        public let id: String
        public let title: String
        public let items: [TestItem]
        public let latestDate: Date
        public let averagePeak: Double
    }
    public struct CategoryGroup: Identifiable, Sendable {
        public let id: String
        public let title: String
        public let sideGroups: [SideGroup]
        public let latestDate: Date
        public let averagePeak: Double
    }
    @Published public private(set) var testItemsBySession: [Identifier: [TestItem]] = [:]
    @Published public var notes: String

    // Trend data (e.g., peak over time)
    @Published public private(set) var peakTrend: [(Date, Double)] = []
    @Published public private(set) var categoryGroups: [CategoryGroup] = []

    public init(stack: CoreDataStack, patient: Patient) {
        self.sessionsRepo = SessionsCoreDataRepository(stack: stack)
        self.testsRepo = TestsCoreDataRepository(stack: stack)
        self.patient = patient
        self.notes = patient.notes ?? ""
        Task { await load() }
    }

    public func load() async {
        do {
            let sess = try await sessionsRepo.sessions(for: patient.id).sorted { $0.date < $1.date }
            self.sessions = sess
            var tmp: [Identifier: [Test]] = [:]
            var items: [Identifier: [TestItem]] = [:]
            var trend: [(Date, Double)] = []
            var categoryBuckets: [String: [String: [TestItem]]] = [:]
            for s in sess {
                let tests = try await testsRepo.tests(for: s.id).sorted { ($0.startedAt) < ($1.startedAt) }
                tmp[s.id] = tests
                var sessionItems: [TestItem] = []
                for t in tests {
                    let batches = try await testsRepo.samples(for: t.id)
                    // Heavy work off main: reconstruct + decimate
                    let samples: [TimedSample] = await Task.detached(priority: .userInitiated) {
                        let full = Self.reconstructSamples(batches: batches)
                        return Self.decimate(samples: full, maxPoints: 400)
                    }.value
                    let t0 = samples.first(where: { $0.value > 0.01 })?.timestampMs ?? (samples.first?.timestampMs ?? 0)
                    let res = computePostTestMetrics(samples: samples, t0Ms: t0)
                    let item = TestItem(id: t.id, test: t, samples: samples, result: res)
                    sessionItems.append(item)
                    let when = t.endedAt ?? t.startedAt
                    trend.append((when, res.peak))
                    let catKey = categoryKey(for: t)
                    let sideKey = sideKey(for: t)
                    if categoryBuckets[catKey] == nil { categoryBuckets[catKey] = [:] }
                    categoryBuckets[catKey]?[sideKey, default: []].append(item)
                }
                items[s.id] = sessionItems
            }
            self.testsBySession = tmp
            self.testItemsBySession = items
            self.peakTrend = trend.sorted { $0.0 < $1.0 }
            self.categoryGroups = categoryBuckets.map { key, sides in
                let title = categoryTitle(forKey: key)
                let sideGroups: [SideGroup] = sides.map { side, tests in
                    let sorted = tests.sorted { $0.test.startedAt < $1.test.startedAt }
                    let latest = sorted.last?.test.startedAt ?? Date.distantPast
                    let avg = sorted.map { $0.result.peak }.average
                    return SideGroup(
                        id: side,
                        title: sideTitle(for: side),
                        items: sorted,
                        latestDate: latest,
                        averagePeak: avg
                    )
                }
                .sorted { $0.title < $1.title }
                let latest = sideGroups.map { $0.latestDate }.max() ?? Date.distantPast
                let avg = sideGroups.flatMap { $0.items.map { $0.result.peak } }.average
                return CategoryGroup(
                    id: key,
                    title: title,
                    sideGroups: sideGroups,
                    latestDate: latest,
                    averagePeak: avg
                )
            }
            .sorted { $0.title < $1.title }
        } catch {
            // surface error
        }
    }

    // MARK: - Heavy helpers (non-isolated)
    private func categoryKey(for test: Test) -> String {
        let base = baseLabel(for: test)
        let part = (test.bodyPart?.capitalized).nonEmpty ?? "General"
        return base + "|" + part
    }

    private func categoryTitle(forKey key: String) -> String {
        let comps = key.split(separator: "|")
        guard comps.count == 2 else { return key }
        let base = String(comps[0])
        let part = String(comps[1])
        return part == "General" ? base : "\(base) · \(part)"
    }

    private func baseLabel(for test: Test) -> String {
        if let label = test.label, let first = label.split(separator: " ").first {
            return String(first)
        }
        return "General"
    }

    private func sideKey(for test: Test) -> String {
        (test.side?.uppercased()).nonEmpty ?? "Unknown"
    }

    private func sideTitle(for side: String) -> String {
        switch side {
        case "L": return "Left"
        case "R": return "Right"
        case "B": return "Bilateral"
        default: return "Unknown"
        }
    }
    nonisolated private static func reconstructSamples(batches: [SampleBatch]) -> [TimedSample] {
        var all: [TimedSample] = []
        for b in batches.sorted(by: { $0.startTimeMs < $1.startTimeMs }) {
            var current = Int64(b.startTimeMs)
            let dtMs = Int64((1000.0 / b.sampleRateHz).rounded())
            var force = b.firstForce_mN
            all.append(TimedSample(timestampMs: current, value: Double(force) / 1000.0))
            for d in b.deltaForces_mN {
                force = force &+ d
                current += dtMs
                all.append(TimedSample(timestampMs: current, value: Double(force) / 1000.0))
            }
        }
        return all
    }

    nonisolated private static func decimate(samples: [TimedSample], maxPoints: Int) -> [TimedSample] {
        guard samples.count > maxPoints, maxPoints > 2 else { return samples }
        let stride = Int(ceil(Double(samples.count) / Double(maxPoints)))
        var out: [TimedSample] = []
        out.reserveCapacity(min(maxPoints, samples.count))
        for i in 0..<samples.count where i % stride == 0 { out.append(samples[i]) }
        if let last = samples.last, out.last?.timestampMs != last.timestampMs { out.append(last) }
        return out
    }
}

private extension Optional where Wrapped == String {
    var nonEmpty: String? {
        guard let value = self, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return value
    }
}

private extension Collection where Element == Double {
    var average: Double {
        guard !isEmpty else { return 0 }
        return reduce(0, +) / Double(count)
    }
}
