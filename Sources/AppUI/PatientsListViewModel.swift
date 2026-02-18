import Foundation
import Domain
import Persistence

@MainActor
public final class PatientsListViewModel: ObservableObject {
    private let patientsRepo: PatientsRepository
    private let sessionsRepo: SessionsRepository
    private let stack: CoreDataStack

    @Published public private(set) var patients: [Patient] = []
    @Published public var query: String = "" { didSet { applyFilters() } }
    @Published public var filtered: [Patient] = []

    public init(stack: CoreDataStack) {
        self.stack = stack
        self.patientsRepo = PatientsCoreDataRepository(stack: stack)
        self.sessionsRepo = SessionsCoreDataRepository(stack: stack)
        Task { await load() }
    }

    public func load() async {
        do {
            let all = try await patientsRepo.allPatients()
            self.patients = all.sorted { ($0.familyName, $0.givenName) < ($1.familyName, $1.givenName) }
            applyFilters()
        } catch {
            // surface error in UI as needed
        }
    }

    public func seedDemo() async {
        do {
            let seeder = SampleDataSeeder()
            try await seeder.seed(stack: stack)
            await load()
        } catch {
        }
    }

    private func applyFilters() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { filtered = patients; return }
        filtered = patients.filter { p in
            p.givenName.lowercased().contains(q) || p.familyName.lowercased().contains(q) || (p.notes ?? "").lowercased().contains(q)
        }
    }
}
