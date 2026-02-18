import Foundation
import Domain
import Persistence
import StreamKit

@MainActor
public final class DemoDashboardViewModel: ObservableObject {
    private let stack: CoreDataStack
    private let patientsRepo: PatientsRepository
    private let sessionsRepo: SessionsRepository
    private let testsRepo: TestsRepository

    public struct TestItem: Identifiable, Sendable {
        public let id: Identifier
        public let patient: Patient
        public let session: Session
        public let test: Test
        public let samples: [TimedSample]
        public let result: TestResult
    }

    @Published public private(set) var items: [TestItem] = []

    public init() {
        self.stack = CoreDataStack(kind: .inMemory)
        self.patientsRepo = PatientsCoreDataRepository(stack: stack)
        self.sessionsRepo = SessionsCoreDataRepository(stack: stack)
        self.testsRepo = TestsCoreDataRepository(stack: stack)
        Task { await seedAndLoad() }
    }

    public func seedAndLoad() async {
        do {
            let seeder = SampleDataSeeder()
            try await seeder.seed(stack: stack)
            try await loadAll()
        } catch {
        }
    }

    private func loadAll() async throws {
        var out: [TestItem] = []
        let patients = try await patientsRepo.allPatients()
        for p in patients {
            let sessions = try await sessionsRepo.sessions(for: p.id)
            for s in sessions {
                let tests = try await testsRepo.tests(for: s.id)
                for t in tests {
                    let batches = try await testsRepo.samples(for: t.id)
                    let samples = reconstructSamples(batches: batches)
                    // Assume threshold crossing at first non-zero
                    let t0 = samples.first(where: { $0.value > 0.01 })?.timestampMs ?? (samples.first?.timestampMs ?? 0)
                    let res = computePostTestMetrics(samples: samples, t0Ms: t0)
                    out.append(TestItem(id: t.id, patient: p, session: s, test: t, samples: samples, result: res))
                }
            }
        }
        // Sort newest first
        self.items = out.sorted { $0.session.date > $1.session.date }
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
