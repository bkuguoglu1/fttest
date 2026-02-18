import XCTest
@testable import Domain

final class DomainTests: XCTestCase {
    func testInMemoryStoreCRUD() async throws {
        let store = InMemoryStore()
        let patient = Patient(givenName: "Ada", familyName: "Lovelace")
        try await store.create(patient)
        let fetched = try await store.patient(id: patient.id)
        XCTAssertEqual(fetched?.id, patient.id)

        let session = Session(patientId: patient.id)
        try await store.create(session)
        let sessions = try await store.sessions(for: patient.id)
        XCTAssertEqual(sessions.count, 1)

        let device = Device(name: "FET-001", firmwareVersion: "1.0.0")
        try await store.upsert(device)
        let gotDevice = try await store.device(id: device.id)
        XCTAssertEqual(gotDevice?.name, "FET-001")

        let calib = Calibration(deviceId: device.id, slope: 1.0, intercept: 0)
        try await store.saveCalibration(calib)
        let latest = try await store.latestCalibration(for: device.id)
        XCTAssertEqual(latest?.id, calib.id)

        let test = Test(sessionId: session.id, deviceId: device.id)
        try await store.create(test)
        let tests = try await store.tests(for: session.id)
        XCTAssertEqual(tests.count, 1)

        let batch = SampleBatch(testId: test.id, startTimeMs: 0, sampleRateHz: 100, firstForce_mN: 0, deltaForces_mN: [1,2,3])
        try await store.append(samples: batch, to: test.id)
        let batches = try await store.samples(for: test.id)
        XCTAssertEqual(batches.count, 1)
    }
}
