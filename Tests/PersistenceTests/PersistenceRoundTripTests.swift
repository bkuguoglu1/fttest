import XCTest
@testable import Persistence
@testable import Domain

final class PersistenceRoundTripTests: XCTestCase {
    func testSessionTestSampleBatchRoundTrip() async throws {
        let stack = CoreDataStack(kind: .inMemory)
        let patients = PatientsCoreDataRepository(stack: stack)
        let sessions = SessionsCoreDataRepository(stack: stack)
        let devices = DevicesCoreDataRepository(stack: stack)
        let testsRepo = TestsCoreDataRepository(stack: stack)

        let patient = Patient(givenName: "Marie", familyName: "Curie")
        try await patients.create(patient)

        let session = Session(patientId: patient.id)
        try await sessions.create(session)

        let device = Device(name: "FET-Dev", firmwareVersion: "1.0")
        try await devices.upsert(device)

        let test = Test(sessionId: session.id, deviceId: device.id)
        try await testsRepo.create(test)

        let deltas: [Int32] = [1, -1, 2, -2, 3]
        let batch = SampleBatch(testId: test.id, startTimeMs: 123, sampleRateHz: 100, firstForce_mN: 10, deltaForces_mN: deltas)
        try await testsRepo.append(samples: batch, to: test.id)

        let fetchedBatches = try await testsRepo.samples(for: test.id)
        XCTAssertEqual(fetchedBatches.count, 1)
        let fb = fetchedBatches[0]
        XCTAssertEqual(fb.startTimeMs, 123)
        XCTAssertEqual(fb.sampleRateHz, 100)
        XCTAssertEqual(fb.firstForce_mN, 10)
        XCTAssertEqual(fb.deltaForces_mN, deltas)
    }
}
