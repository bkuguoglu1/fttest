import Foundation

/// Simple in-memory repositories suitable for previews and unit tests.
public actor InMemoryStore: PatientsRepository, SessionsRepository, TestsRepository, DevicesRepository {
    private var patients: [Identifier: Patient] = [:]
    private var sessions: [Identifier: Session] = [:]
    private var tests: [Identifier: Test] = [:]
    private var sampleBatchesByTest: [Identifier: [SampleBatch]] = [:]
    private var devices: [Identifier: Device] = [:]
    private var calibrationsByDevice: [Identifier: [Calibration]] = [:]

    public init() {}

    // MARK: PatientsRepository
    public func create(_ patient: Patient) {
        patients[patient.id] = patient
    }

    public func patient(id: Identifier) -> Patient? {
        patients[id]
    }

    public func allPatients() -> [Patient] {
        Array(patients.values).sorted { $0.familyName < $1.familyName }
    }

    public func update(_ patient: Patient) {
        patients[patient.id] = patient
    }

    // MARK: SessionsRepository
    public func create(_ session: Session) {
        sessions[session.id] = session
    }

    public func sessions(for patientId: Identifier) -> [Session] {
        sessions.values.filter { $0.patientId == patientId }.sorted { $0.date < $1.date }
    }

    public func session(id: Identifier) -> Session? {
        sessions[id]
    }

    // MARK: TestsRepository
    public func create(_ test: Test) {
        tests[test.id] = test
    }

    public func tests(for sessionId: Identifier) -> [Test] {
        tests.values.filter { $0.sessionId == sessionId }.sorted { $0.startedAt < $1.startedAt }
    }

    public func append(samples: SampleBatch, to testId: Identifier) {
        var arr = sampleBatchesByTest[testId] ?? []
        arr.append(samples)
        sampleBatchesByTest[testId] = arr
    }

    public func samples(for testId: Identifier) -> [SampleBatch] {
        sampleBatchesByTest[testId] ?? []
    }

    // MARK: DevicesRepository
    public func upsert(_ device: Device) {
        devices[device.id] = device
    }

    public func device(id: Identifier) -> Device? {
        devices[id]
    }

    public func allDevices() -> [Device] {
        Array(devices.values).sorted { $0.name < $1.name }
    }

    public func latestCalibration(for deviceId: Identifier) -> Calibration? {
        calibrationsByDevice[deviceId]?.sorted { $0.date > $1.date }.first
    }

    public func saveCalibration(_ calibration: Calibration) {
        calibrationsByDevice[calibration.deviceId, default: []].append(calibration)
    }
}
