import Foundation

/// Abstraction for managing patients.
public protocol PatientsRepository: Sendable {
    func create(_ patient: Patient) async throws
    func patient(id: Identifier) async throws -> Patient?
    func allPatients() async throws -> [Patient]
    func update(_ patient: Patient) async throws
}

/// Abstraction for managing sessions.
public protocol SessionsRepository: Sendable {
    func create(_ session: Session) async throws
    func sessions(for patientId: Identifier) async throws -> [Session]
    func session(id: Identifier) async throws -> Session?
}

/// Abstraction for managing tests.
public protocol TestsRepository: Sendable {
    func create(_ test: Test) async throws
    func tests(for sessionId: Identifier) async throws -> [Test]
    func append(samples: SampleBatch, to testId: Identifier) async throws
    func samples(for testId: Identifier) async throws -> [SampleBatch]
}

/// Abstraction for managing devices.
public protocol DevicesRepository: Sendable {
    func upsert(_ device: Device) async throws
    func device(id: Identifier) async throws -> Device?
    func allDevices() async throws -> [Device]
    func latestCalibration(for deviceId: Identifier) async throws -> Calibration?
    func saveCalibration(_ calibration: Calibration) async throws
}
