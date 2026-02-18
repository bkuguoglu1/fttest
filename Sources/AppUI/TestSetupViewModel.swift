import Foundation
import Domain
import Persistence

public struct TestProtocolPreset: Sendable, Equatable, Hashable {
    public var name: String
    public var durationSec: Int
    public var thresholdN: Double
    public var units: String // e.g., "N"
    public var sampleRateHz: Double
}

public enum TestSide: String, CaseIterable, Sendable { case left = "L", right = "R" }

@MainActor
public final class TestSetupViewModel: ObservableObject {
    private let sessionsRepo: SessionsRepository
    private let testsRepo: TestsRepository
    private let patientsRepo: PatientsRepository
    private let devicesRepo: DevicesRepository

    @Published public private(set) var patients: [Patient] = []

    @Published public var selectedPatient: Patient?
    @Published public var selectedPreset: TestProtocolPreset = .init(name: "Default", durationSec: 10, thresholdN: 0.5, units: "N", sampleRateHz: 200)
    @Published public var selectedSide: TestSide = .right
    @Published public var notes: String = ""

    public struct SavedContext: Sendable {
        public let session: Session
        public let test: Test
        public let preset: TestProtocolPreset
        public let side: TestSide
        public let notes: String
    }

    public init(stack: CoreDataStack) {
        self.sessionsRepo = SessionsCoreDataRepository(stack: stack)
        self.testsRepo = TestsCoreDataRepository(stack: stack)
        self.patientsRepo = PatientsCoreDataRepository(stack: stack)
        self.devicesRepo = DevicesCoreDataRepository(stack: stack)
        Task { await loadPatients() }
    }

    private func loadPatients() async {
        do { patients = try await patientsRepo.allPatients().sorted { $0.familyName < $1.familyName } } catch {
            patients = []
        }
    }

    public func saveAndCreateTest(deviceId: Identifier) async throws -> SavedContext {
        guard let patient = selectedPatient else { throw NSError(domain: "setup", code: 1) }
        let session = Session(patientId: patient.id, notes: notes)
        try await sessionsRepo.create(session)
        let test = Test(sessionId: session.id, deviceId: deviceId)
        try await testsRepo.create(test)
        return SavedContext(session: session, test: test, preset: selectedPreset, side: selectedSide, notes: notes)
    }
}
