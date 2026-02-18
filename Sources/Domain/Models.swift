import Foundation

/// Unique identifier typealias for clarity.
public typealias Identifier = UUID

/// Represents a patient in the system.
public struct Patient: Sendable, Hashable, Codable, Identifiable {
    public var id: Identifier
    public var givenName: String
    public var familyName: String
    public var dateOfBirth: Date?
    public var notes: String?

    /// Creates a new patient domain model.
    public init(id: Identifier = UUID(), givenName: String, familyName: String, dateOfBirth: Date? = nil, notes: String? = nil) {
        self.id = id
        self.givenName = givenName
        self.familyName = familyName
        self.dateOfBirth = dateOfBirth
        self.notes = notes
    }
}

/// Represents a device used for tests.
public struct Device: Sendable, Hashable, Codable, Identifiable {
    public var id: Identifier
    public var name: String
    public var firmwareVersion: String?
    public var hardwareRevision: String?

    public init(id: Identifier = UUID(), name: String, firmwareVersion: String? = nil, hardwareRevision: String? = nil) {
        self.id = id
        self.name = name
        self.firmwareVersion = firmwareVersion
        self.hardwareRevision = hardwareRevision
    }
}

/// Calibration information for a device.
public struct Calibration: Sendable, Hashable, Codable, Identifiable {
    public var id: Identifier
    public var deviceId: Identifier
    public var date: Date
    public var slope: Double
    public var intercept: Double
    public var quadratic: Double? // optional quadratic term a for ax^2 + bx + c
    public var degree: Int // 1 or 2

    public init(id: Identifier = UUID(), deviceId: Identifier, date: Date = Date(), slope: Double, intercept: Double, quadratic: Double? = nil, degree: Int = 1) {
        self.id = id
        self.deviceId = deviceId
        self.date = date
        self.slope = slope
        self.intercept = intercept
        self.quadratic = quadratic
        self.degree = degree
    }
}

/// A set of raw samples stored in batches for efficiency.
public struct SampleBatch: Sendable, Hashable, Codable, Identifiable {
    public var id: Identifier
    public var testId: Identifier
    /// Epoch milliseconds corresponding to the first sample in this batch.
    public var startTimeMs: Int64
    /// Uniform sampling rate in Hz for this batch.
    public var sampleRateHz: Double
    /// Delta-encoded forces in milli-Newton (mN) relative to the first absolute value.
    public var deltaForces_mN: [Int32]
    /// Absolute first value in mN to reconstruct series.
    public var firstForce_mN: Int32

    public init(id: Identifier = UUID(), testId: Identifier, startTimeMs: Int64, sampleRateHz: Double, firstForce_mN: Int32, deltaForces_mN: [Int32]) {
        self.id = id
        self.testId = testId
        self.startTimeMs = startTimeMs
        self.sampleRateHz = sampleRateHz
        self.firstForce_mN = firstForce_mN
        self.deltaForces_mN = deltaForces_mN
    }
}

/// A single test performed in a session.
public struct Test: Sendable, Hashable, Codable, Identifiable {
    public var id: Identifier
    public var sessionId: Identifier
    public var deviceId: Identifier
    public var startedAt: Date
    public var endedAt: Date?
    public var calibrationId: Identifier?
    public var label: String?
    public var bodyPart: String?
    public var side: String?

    public init(id: Identifier = UUID(), sessionId: Identifier, deviceId: Identifier, startedAt: Date = Date(), endedAt: Date? = nil, calibrationId: Identifier? = nil, label: String? = nil, bodyPart: String? = nil, side: String? = nil) {
        self.id = id
        self.sessionId = sessionId
        self.deviceId = deviceId
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.calibrationId = calibrationId
        self.label = label
        self.bodyPart = bodyPart
        self.side = side
    }
}

/// A session groups multiple tests for a patient and date/time.
public struct Session: Sendable, Hashable, Codable, Identifiable {
    public var id: Identifier
    public var patientId: Identifier
    public var date: Date
    public var notes: String?

    public init(id: Identifier = UUID(), patientId: Identifier, date: Date = Date(), notes: String? = nil) {
        self.id = id
        self.patientId = patientId
        self.date = date
        self.notes = notes
    }
}

/// Export metadata for generated reports or data exports.
public struct Export: Sendable, Hashable, Codable, Identifiable {
    public var id: Identifier
    public var sessionId: Identifier
    public var createdAt: Date
    public var format: String // e.g., "pdf", "csv", "json"
    public var url: URL?

    public init(id: Identifier = UUID(), sessionId: Identifier, createdAt: Date = Date(), format: String, url: URL? = nil) {
        self.id = id
        self.sessionId = sessionId
        self.createdAt = createdAt
        self.format = format
        self.url = url
    }
}

/// Results from a completed force test analysis
public struct TestResult: Sendable, Equatable {
    public let t0Ms: Int64
    public let tPeakMs: Int64
    public let peak: Double
    public let timeToPeakMs: Int64
    public let impulse: Double
    public let rfd: Double
    public let fatigueIndex: Double

    public init(t0Ms: Int64, tPeakMs: Int64, peak: Double, timeToPeakMs: Int64, impulse: Double, rfd: Double, fatigueIndex: Double) {
        self.t0Ms = t0Ms
        self.tPeakMs = tPeakMs
        self.peak = peak
        self.timeToPeakMs = timeToPeakMs
        self.impulse = impulse
        self.rfd = rfd
        self.fatigueIndex = fatigueIndex
    }
}
