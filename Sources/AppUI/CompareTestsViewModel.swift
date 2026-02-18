import Foundation
import Domain
import Persistence
import StreamKit

@MainActor
public final class CompareTestsViewModel: ObservableObject {
    private let sessionsRepo: SessionsRepository
    private let testsRepo: TestsRepository

    public let patient: Patient
    @Published public private(set) var tests: [Test] = []
    @Published public var selectedTestIds: Set<Identifier> = []
    @Published public private(set) var samplesByTest: [Identifier: [TimedSample]] = [:]
    @Published public private(set) var t0ByTest: [Identifier: Int64] = [:]

    public init(stack: CoreDataStack, patient: Patient) {
        self.sessionsRepo = SessionsCoreDataRepository(stack: stack)
        self.testsRepo = TestsCoreDataRepository(stack: stack)
        self.patient = patient
        Task { await load() }
    }

    public func load() async {
        do {
            let sessions = try await sessionsRepo.sessions(for: patient.id)
            let allTests = try await withThrowingTaskGroup(of: [Test].self) { group -> [Test] in
                for s in sessions {
                    group.addTask { try await self.testsRepo.tests(for: s.id) }
                }
                var acc: [Test] = []
                for try await t in group { acc.append(contentsOf: t) }
                return acc.sorted { ($0.startedAt) < ($1.startedAt) }
            }
            self.tests = allTests
            var samplesMap: [Identifier: [TimedSample]] = [:]
            var t0Map: [Identifier: Int64] = [:]
            for t in allTests { 
                let batches = try await testsRepo.samples(for: t.id)
                let samples = reconstructSamples(batches: batches)
                samplesMap[t.id] = samples
                let t0 = samples.first(where: { $0.value > 0.01 })?.timestampMs ?? (samples.first?.timestampMs ?? 0)
                t0Map[t.id] = t0
            }
            self.samplesByTest = samplesMap
            self.t0ByTest = t0Map
        } catch {
            // surface error to UI if desired
        }
    }

    private func reconstructSamples(batches: [SampleBatch]) -> [TimedSample] {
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
}
