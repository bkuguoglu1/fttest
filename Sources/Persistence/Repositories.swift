import Foundation
import CoreData
import Domain

public final class PatientsCoreDataRepository: PatientsRepository {
    private let stack: CoreDataStack
    public init(stack: CoreDataStack) { self.stack = stack }

    public func create(_ patient: Patient) async throws {
        try await stack.container.performBackgroundTask { ctx in
            let entity = NSEntityDescription.insertNewObject(forEntityName: "CDPatient", into: ctx)
            entity.setValue(patient.id, forKey: "id")
            entity.setValue(patient.givenName, forKey: "givenName")
            entity.setValue(patient.familyName, forKey: "familyName")
            entity.setValue(patient.dateOfBirth, forKey: "dateOfBirth")
            entity.setValue(patient.notes, forKey: "notes")
            try ctx.save()
        }
    }

    public func patient(id: Identifier) async throws -> Patient? {
        try await stack.container.viewContext.perform { [stack] in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDPatient")
            req.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            req.fetchLimit = 1
            guard let obj = try stack.container.viewContext.fetch(req).first else { return nil }
            return Patient(
                id: obj.value(forKey: "id") as! UUID,
                givenName: obj.value(forKey: "givenName") as! String,
                familyName: obj.value(forKey: "familyName") as! String,
                dateOfBirth: obj.value(forKey: "dateOfBirth") as? Date,
                notes: obj.value(forKey: "notes") as? String
            )
        }
    }

    public func allPatients() async throws -> [Patient] {
        try await stack.container.viewContext.perform { [stack] in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDPatient")
            let arr = try stack.container.viewContext.fetch(req)
            return arr.map { obj in
                Patient(
                    id: obj.value(forKey: "id") as! UUID,
                    givenName: obj.value(forKey: "givenName") as! String,
                    familyName: obj.value(forKey: "familyName") as! String,
                    dateOfBirth: obj.value(forKey: "dateOfBirth") as? Date,
                    notes: obj.value(forKey: "notes") as? String
                )
            }
        }
    }

    public func update(_ patient: Patient) async throws {
        try await stack.container.performBackgroundTask { ctx in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDPatient")
            req.predicate = NSPredicate(format: "id == %@", patient.id as CVarArg)
            guard let obj = try ctx.fetch(req).first else { return }
            obj.setValue(patient.givenName, forKey: "givenName")
            obj.setValue(patient.familyName, forKey: "familyName")
            obj.setValue(patient.dateOfBirth, forKey: "dateOfBirth")
            obj.setValue(patient.notes, forKey: "notes")
            try ctx.save()
        }
    }
}

public final class SessionsCoreDataRepository: SessionsRepository {
    private let stack: CoreDataStack
    public init(stack: CoreDataStack) { self.stack = stack }

    public func create(_ session: Session) async throws {
        try await stack.container.performBackgroundTask { ctx in
            let entity = NSEntityDescription.insertNewObject(forEntityName: "CDSession", into: ctx)
            entity.setValue(session.id, forKey: "id")
            entity.setValue(session.date, forKey: "date")
            entity.setValue(session.notes, forKey: "notes")

            let patientReq = NSFetchRequest<NSManagedObject>(entityName: "CDPatient")
            patientReq.predicate = NSPredicate(format: "id == %@", session.patientId as CVarArg)
            if let patient = try ctx.fetch(patientReq).first {
                entity.setValue(patient, forKey: "patient")
            }
            try ctx.save()
        }
    }

    public func sessions(for patientId: Identifier) async throws -> [Session] {
        try await stack.container.viewContext.perform { [stack] in
            // Join via relationship patient -> sessions
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDSession")
            req.predicate = NSPredicate(format: "patient.id == %@", patientId as CVarArg)
            let arr = try stack.container.viewContext.fetch(req)
            return arr.map { obj in
                Session(
                    id: obj.value(forKey: "id") as! UUID,
                    patientId: patientId,
                    date: obj.value(forKey: "date") as! Date,
                    notes: obj.value(forKey: "notes") as? String
                )
            }
        }
    }

    public func session(id: Identifier) async throws -> Session? {
        try await stack.container.viewContext.perform { [stack] in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDSession")
            req.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            req.fetchLimit = 1
            guard let obj = try stack.container.viewContext.fetch(req).first else { return nil }
            // We need patientId via relationship
            let patient = obj.value(forKey: "patient") as? NSManagedObject
            let pid = patient?.value(forKey: "id") as? UUID ?? UUID()
            return Session(
                id: obj.value(forKey: "id") as! UUID,
                patientId: pid,
                date: obj.value(forKey: "date") as! Date,
                notes: obj.value(forKey: "notes") as? String
            )
        }
    }
}

public final class TestsCoreDataRepository: TestsRepository {
    private let stack: CoreDataStack
    public init(stack: CoreDataStack) { self.stack = stack }

    public func create(_ test: Test) async throws {
        try await stack.container.performBackgroundTask { ctx in
            let entity = NSEntityDescription.insertNewObject(forEntityName: "CDTest", into: ctx)
            entity.setValue(test.id, forKey: "id")
            entity.setValue(test.startedAt, forKey: "startedAt")
            entity.setValue(test.endedAt, forKey: "endedAt")
            entity.setValue(test.calibrationId, forKey: "calibrationId")
            entity.setValue(test.label, forKey: "label")
            entity.setValue(test.bodyPart, forKey: "bodyPart")
            entity.setValue(test.side, forKey: "side")
            // relationships set by fetch & assign
            let sessionReq = NSFetchRequest<NSManagedObject>(entityName: "CDSession")
            sessionReq.predicate = NSPredicate(format: "id == %@", test.sessionId as CVarArg)
            let deviceReq = NSFetchRequest<NSManagedObject>(entityName: "CDDevice")
            deviceReq.predicate = NSPredicate(format: "id == %@", test.deviceId as CVarArg)
            let session = try ctx.fetch(sessionReq).first
            let device = try ctx.fetch(deviceReq).first
            entity.setValue(session, forKey: "session")
            entity.setValue(device, forKey: "device")

            try ctx.save()
        }
    }

    public func tests(for sessionId: Identifier) async throws -> [Test] {
        try await stack.container.viewContext.perform { [stack] in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDTest")
            req.predicate = NSPredicate(format: "session.id == %@", sessionId as CVarArg)
            let arr = try stack.container.viewContext.fetch(req)
            return arr.map { obj in
                let device = obj.value(forKey: "device") as? NSManagedObject
                let deviceId = device?.value(forKey: "id") as? UUID ?? UUID()
                return Test(
                    id: obj.value(forKey: "id") as! UUID,
                    sessionId: sessionId,
                    deviceId: deviceId,
                    startedAt: obj.value(forKey: "startedAt") as! Date,
                    endedAt: obj.value(forKey: "endedAt") as? Date,
                    calibrationId: obj.value(forKey: "calibrationId") as? UUID,
                    label: obj.value(forKey: "label") as? String,
                    bodyPart: obj.value(forKey: "bodyPart") as? String,
                    side: obj.value(forKey: "side") as? String
                )
            }
        }
    }

    public func append(samples: SampleBatch, to testId: Identifier) async throws {
        try await stack.container.performBackgroundTask { ctx in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDTest")
            req.predicate = NSPredicate(format: "id == %@", testId as CVarArg)
            guard let test = try ctx.fetch(req).first else { return }
            let batch = NSEntityDescription.insertNewObject(forEntityName: "CDSampleBatch", into: ctx)
            batch.setValue(samples.id, forKey: "id")
            batch.setValue(samples.startTimeMs, forKey: "startTimeMs")
            batch.setValue(samples.sampleRateHz, forKey: "sampleRateHz")
            batch.setValue(samples.firstForce_mN, forKey: "firstForce_mN")
            let compressed = try compressDeltaEncoded(samples.firstForce_mN, deltas: samples.deltaForces_mN)
            batch.setValue(compressed, forKey: "deltaData")
            batch.setValue(test, forKey: "test")
            try ctx.save()
        }
    }

    public func samples(for testId: Identifier) async throws -> [SampleBatch] {
        try await stack.container.viewContext.perform { [stack] in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDSampleBatch")
            req.predicate = NSPredicate(format: "test.id == %@", testId as CVarArg)
            let arr = try stack.container.viewContext.fetch(req)
            return try arr.map { obj in
                let data = obj.value(forKey: "deltaData") as! Data
                let decompressed = try decompressDeltaEncoded(data)
                return SampleBatch(
                    id: obj.value(forKey: "id") as! UUID,
                    testId: testId,
                    startTimeMs: obj.value(forKey: "startTimeMs") as! Int64,
                    sampleRateHz: obj.value(forKey: "sampleRateHz") as! Double,
                    firstForce_mN: decompressed.first,
                    deltaForces_mN: decompressed.deltas
                )
            }
        }
    }
}

public final class DevicesCoreDataRepository: DevicesRepository {
    private let stack: CoreDataStack
    public init(stack: CoreDataStack) { self.stack = stack }

    public func upsert(_ device: Device) async throws {
        try await stack.container.performBackgroundTask { ctx in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDDevice")
            req.predicate = NSPredicate(format: "id == %@", device.id as CVarArg)
            let obj = try ctx.fetch(req).first ?? NSEntityDescription.insertNewObject(forEntityName: "CDDevice", into: ctx)
            obj.setValue(device.id, forKey: "id")
            obj.setValue(device.name, forKey: "name")
            obj.setValue(device.firmwareVersion, forKey: "firmwareVersion")
            obj.setValue(device.hardwareRevision, forKey: "hardwareRevision")
            try ctx.save()
        }
    }

    public func device(id: Identifier) async throws -> Device? {
        try await stack.container.viewContext.perform { [stack] in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDDevice")
            req.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            req.fetchLimit = 1
            guard let obj = try stack.container.viewContext.fetch(req).first else { return nil }
            return Device(
                id: obj.value(forKey: "id") as! UUID,
                name: obj.value(forKey: "name") as! String,
                firmwareVersion: obj.value(forKey: "firmwareVersion") as? String,
                hardwareRevision: obj.value(forKey: "hardwareRevision") as? String
            )
        }
    }

    public func allDevices() async throws -> [Device] {
        try await stack.container.viewContext.perform { [stack] in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDDevice")
            let arr = try stack.container.viewContext.fetch(req)
            return arr.map { obj in
                Device(
                    id: obj.value(forKey: "id") as! UUID,
                    name: obj.value(forKey: "name") as! String,
                    firmwareVersion: obj.value(forKey: "firmwareVersion") as? String,
                    hardwareRevision: obj.value(forKey: "hardwareRevision") as? String
                )
            }
        }
    }

    public func latestCalibration(for deviceId: Identifier) async throws -> Calibration? {
        try await stack.container.viewContext.perform { [stack] in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDCalibration")
            req.predicate = NSPredicate(format: "device.id == %@", deviceId as CVarArg)
            req.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
            req.fetchLimit = 1
            guard let obj = try stack.container.viewContext.fetch(req).first else { return nil }
            return Calibration(
                id: obj.value(forKey: "id") as! UUID,
                deviceId: deviceId,
                date: obj.value(forKey: "date") as! Date,
                slope: obj.value(forKey: "slope") as! Double,
                intercept: obj.value(forKey: "intercept") as! Double,
                quadratic: obj.value(forKey: "quadratic") as? Double,
                degree: Int((obj.value(forKey: "degree") as? Int16) ?? 1)
            )
        }
    }

    public func saveCalibration(_ calibration: Calibration) async throws {
        try await stack.container.performBackgroundTask { ctx in
            let req = NSFetchRequest<NSManagedObject>(entityName: "CDDevice")
            req.predicate = NSPredicate(format: "id == %@", calibration.deviceId as CVarArg)
            guard let device = try ctx.fetch(req).first else { return }
            let obj = NSEntityDescription.insertNewObject(forEntityName: "CDCalibration", into: ctx)
            obj.setValue(calibration.id, forKey: "id")
            obj.setValue(calibration.date, forKey: "date")
            obj.setValue(calibration.slope, forKey: "slope")
            obj.setValue(calibration.intercept, forKey: "intercept")
            obj.setValue(calibration.quadratic, forKey: "quadratic")
            obj.setValue(Int16(calibration.degree), forKey: "degree")
            obj.setValue(device, forKey: "device")
            try ctx.save()
        }
    }
}
