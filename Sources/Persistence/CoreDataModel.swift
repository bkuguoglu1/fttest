import Foundation
import CoreData

public enum CoreDataModelBuilder {
    public static func makeModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()

        // MARK: Patient
        let patient = NSEntityDescription()
        patient.name = "CDPatient"
        patient.managedObjectClassName = "NSManagedObject"
        patient.properties = [
            makeAttribute("id", .UUIDAttributeType, isOptional: false),
            makeAttribute("givenName", .stringAttributeType),
            makeAttribute("familyName", .stringAttributeType),
            makeAttribute("dateOfBirth", .dateAttributeType, isOptional: true),
            makeAttribute("notes", .stringAttributeType, isOptional: true)
        ]

        // MARK: Session
        let session = NSEntityDescription()
        session.name = "CDSession"
        session.managedObjectClassName = "NSManagedObject"
        session.properties = [
            makeAttribute("id", .UUIDAttributeType, isOptional: false),
            makeAttribute("date", .dateAttributeType),
            makeAttribute("notes", .stringAttributeType, isOptional: true)
        ]

        // MARK: Device
        let device = NSEntityDescription()
        device.name = "CDDevice"
        device.managedObjectClassName = "NSManagedObject"
        device.properties = [
            makeAttribute("id", .UUIDAttributeType, isOptional: false),
            makeAttribute("name", .stringAttributeType),
            makeAttribute("firmwareVersion", .stringAttributeType, isOptional: true),
            makeAttribute("hardwareRevision", .stringAttributeType, isOptional: true)
        ]

        // MARK: Calibration
        let calibration = NSEntityDescription()
        calibration.name = "CDCalibration"
        calibration.managedObjectClassName = "NSManagedObject"
        calibration.properties = [
            makeAttribute("id", .UUIDAttributeType, isOptional: false),
            makeAttribute("date", .dateAttributeType),
            makeAttribute("slope", .doubleAttributeType),
            makeAttribute("intercept", .doubleAttributeType),
            makeAttribute("quadratic", .doubleAttributeType, isOptional: true),
            makeAttribute("degree", .integer16AttributeType)
        ]

        // MARK: Test
        let test = NSEntityDescription()
        test.name = "CDTest"
        test.managedObjectClassName = "NSManagedObject"
        test.properties = [
            makeAttribute("id", .UUIDAttributeType, isOptional: false),
            makeAttribute("startedAt", .dateAttributeType),
            makeAttribute("endedAt", .dateAttributeType, isOptional: true),
            makeAttribute("calibrationId", .UUIDAttributeType, isOptional: true),
            makeAttribute("label", .stringAttributeType, isOptional: true),
            makeAttribute("bodyPart", .stringAttributeType, isOptional: true),
            makeAttribute("side", .stringAttributeType, isOptional: true)
        ]

        // MARK: SampleBatch
        let sampleBatch = NSEntityDescription()
        sampleBatch.name = "CDSampleBatch"
        sampleBatch.managedObjectClassName = "NSManagedObject"
        sampleBatch.properties = [
            makeAttribute("id", .UUIDAttributeType, isOptional: false),
            makeAttribute("startTimeMs", .integer64AttributeType),
            makeAttribute("sampleRateHz", .doubleAttributeType),
            makeAttribute("firstForce_mN", .integer32AttributeType),
            makeAttribute("deltaData", .binaryDataAttributeType)
        ]

        // MARK: Export
        let export = NSEntityDescription()
        export.name = "CDExport"
        export.managedObjectClassName = "NSManagedObject"
        export.properties = [
            makeAttribute("id", .UUIDAttributeType, isOptional: false),
            makeAttribute("createdAt", .dateAttributeType),
            makeAttribute("format", .stringAttributeType),
            makeAttribute("urlString", .stringAttributeType, isOptional: true)
        ]

        // Relationships
        let patient_sessions = makeToMany(name: "sessions", destination: session, inverseName: "patient")
        let session_patient = makeToOne(name: "patient", destination: patient, inverseName: "sessions")
        patient.properties.append(patient_sessions)
        session.properties.append(session_patient)

        let session_tests = makeToMany(name: "tests", destination: test, inverseName: "session")
        let test_session = makeToOne(name: "session", destination: session, inverseName: "tests")
        session.properties.append(session_tests)
        test.properties.append(test_session)

        let device_tests = makeToMany(name: "tests", destination: test, inverseName: "device")
        let test_device = makeToOne(name: "device", destination: device, inverseName: "tests")
        device.properties.append(device_tests)
        test.properties.append(test_device)

        let device_calibs = makeToMany(name: "calibrations", destination: calibration, inverseName: "device")
        let calib_device = makeToOne(name: "device", destination: device, inverseName: "calibrations")
        device.properties.append(device_calibs)
        calibration.properties.append(calib_device)

        let test_batches = makeToMany(name: "batches", destination: sampleBatch, inverseName: "test")
        let batch_test = makeToOne(name: "test", destination: test, inverseName: "batches")
        test.properties.append(test_batches)
        sampleBatch.properties.append(batch_test)

        let session_exports = makeToMany(name: "exports", destination: export, inverseName: "session")
        let export_session = makeToOne(name: "session", destination: session, inverseName: "exports")
        session.properties.append(session_exports)
        export.properties.append(export_session)

        model.entities = [patient, session, device, calibration, test, sampleBatch, export]
        return model
    }

    private static func makeAttribute(_ name: String, _ type: NSAttributeType, isOptional: Bool = false) -> NSAttributeDescription {
        let attr = NSAttributeDescription()
        attr.name = name
        attr.attributeType = type
        attr.isOptional = isOptional
        return attr
    }

    private static func makeToOne(name: String, destination: NSEntityDescription, inverseName: String) -> NSRelationshipDescription {
        let rel = NSRelationshipDescription()
        rel.name = name
        rel.destinationEntity = destination
        rel.maxCount = 1
        rel.minCount = 0
        rel.deleteRule = .nullifyDeleteRule
        let inverse = NSRelationshipDescription()
        inverse.name = inverseName
        inverse.destinationEntity = destination
        // Inverse will be set outside to the correct relationship; we create placeholder here.
        return rel
    }

    private static func makeToMany(name: String, destination: NSEntityDescription, inverseName: String) -> NSRelationshipDescription {
        let rel = NSRelationshipDescription()
        rel.name = name
        rel.destinationEntity = destination
        rel.maxCount = 0 // to-many
        rel.minCount = 0
        rel.isOrdered = false
        rel.deleteRule = .cascadeDeleteRule
        let inverse = NSRelationshipDescription()
        inverse.name = inverseName
        inverse.destinationEntity = destination
        return rel
    }
}
