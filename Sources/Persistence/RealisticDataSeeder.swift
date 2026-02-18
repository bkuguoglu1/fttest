import Foundation
import Domain

/// Enhanced data seeder with realistic patient profiles and progression patterns
public struct RealisticDataSeeder {
    public init() {}

    // MARK: - Patient Profiles

    struct PatientProfile {
        let patient: Patient
        let baselineStrength: Double  // baseline peak force in Newtons
        let consistency: Double        // 0-1, how consistent their tests are
        let fatigueRate: Double        // how quickly they fatigue
        let progressionRate: Double    // weekly improvement rate (e.g., 0.05 = 5% per week)
        let testPattern: TestPatternType
    }

    enum TestPatternType {
        case athlete              // Explosive, high RFD
        case rehabilitation       // Gradual ramp, moderate fatigue
        case elderly              // Slower ramp, higher fatigue
        case injured              // Asymmetric, weaker side
        case recovering           // Progressive improvement over time
        case chronic              // Plateau with minimal progress
    }

    public func seedRealisticData(patientsRepo: PatientsRepository, sessionsRepo: SessionsRepository, testsRepo: TestsRepository) async throws {

        let profiles: [PatientProfile] = [
            // Elite Athlete - High strength, explosive
            PatientProfile(
                patient: Patient(givenName: "Marcus", familyName: "Johnson", dateOfBirth: date(year: 1995, month: 3, day: 15), notes: "Professional soccer player, ACL recovery"),
                baselineStrength: 2800.0,
                consistency: 0.92,
                fatigueRate: 0.08,
                progressionRate: 0.08,
                testPattern: .athlete
            ),

            // Post-Surgery Rehab - Asymmetric, improving
            PatientProfile(
                patient: Patient(givenName: "Sarah", familyName: "Chen", dateOfBirth: date(year: 1988, month: 7, day: 22), notes: "Hip replacement 8 weeks ago"),
                baselineStrength: 850.0,
                consistency: 0.75,
                fatigueRate: 0.25,
                progressionRate: 0.12,
                testPattern: .recovering
            ),

            // Elderly Patient - Lower strength, higher fatigue
            PatientProfile(
                patient: Patient(givenName: "Robert", familyName: "Williams", dateOfBirth: date(year: 1948, month: 11, day: 8), notes: "Osteoarthritis, balance issues"),
                baselineStrength: 620.0,
                consistency: 0.68,
                fatigueRate: 0.35,
                progressionRate: 0.03,
                testPattern: .elderly
            ),

            // Chronic Pain - Inconsistent, plateau
            PatientProfile(
                patient: Patient(givenName: "Emily", familyName: "Rodriguez", dateOfBirth: date(year: 1982, month: 5, day: 30), notes: "Chronic lower back pain"),
                baselineStrength: 1100.0,
                consistency: 0.58,
                fatigueRate: 0.22,
                progressionRate: 0.01,
                testPattern: .chronic
            ),

            // Active Adult - Good baseline
            PatientProfile(
                patient: Patient(givenName: "David", familyName: "Kim", dateOfBirth: date(year: 1990, month: 9, day: 12), notes: "Weekend warrior, knee tracking"),
                baselineStrength: 1850.0,
                consistency: 0.85,
                fatigueRate: 0.15,
                progressionRate: 0.05,
                testPattern: .rehabilitation
            ),

            // ACL Injury - Asymmetric weakness
            PatientProfile(
                patient: Patient(givenName: "Jessica", familyName: "Taylor", dateOfBirth: date(year: 1999, month: 2, day: 5), notes: "ACL tear, conservative treatment"),
                baselineStrength: 1200.0,
                consistency: 0.72,
                fatigueRate: 0.18,
                progressionRate: 0.09,
                testPattern: .injured
            )
        ]

        // Create all patients
        for profile in profiles {
            try await patientsRepo.create(profile.patient)
        }

        // Create sessions and tests for each patient
        let now = Date()
        let device = Device(name: "FET-Pro-001", firmwareVersion: "2.1.4", hardwareRevision: "v3")

        for profile in profiles {
            // Create sessions over 8 weeks (2 sessions per week)
            for weekOffset in [0, -1, -2, -3, -4, -5, -6, -7] {
                let session1Date = now.addingTimeInterval(Double(weekOffset * 7 * 24 * 3600))
                let session2Date = session1Date.addingTimeInterval(3 * 24 * 3600) // 3 days later

                for sessionDate in [session1Date, session2Date] {
                    let session = Session(patientId: profile.patient.id, date: sessionDate, notes: weekOffset == 0 ? "Baseline assessment" : nil)
                    try await sessionsRepo.create(session)

                    // Create multiple tests per session
                    try await createTestsForSession(
                        session: session,
                        profile: profile,
                        weekOffset: abs(weekOffset),
                        device: device,
                        testsRepo: testsRepo
                    )
                }
            }
        }
    }

    private func createTestsForSession(
        session: Session,
        profile: PatientProfile,
        weekOffset: Int,
        device: Device,
        testsRepo: TestsRepository
    ) async throws {

        var testStart = session.date

        // Calculate current strength based on progression
        let weeklyGain = profile.baselineStrength * profile.progressionRate
        let currentStrength = profile.baselineStrength / 1000.0 + (Double(weekOffset) * weeklyGain / 1000.0)

        // Body parts and test configurations
        let testConfigs: [(bodyPart: String, side: String, reps: Int)] = [
            ("Quadriceps", "R", 3),
            ("Quadriceps", "L", 3),
            ("Hamstring", "R", 3),
            ("Hamstring", "L", 3)
        ]

        for config in testConfigs {
            // Create multiple reps per body part
            for rep in 1...config.reps {
                let testDuration = 5
                let sampleRateHz = 200.0

                // Apply asymmetry for injured patients
                var strength = currentStrength
                if profile.testPattern == .injured && config.side == "L" {
                    strength *= 0.65 // 35% deficit on injured side
                } else if profile.testPattern == .recovering && config.side == "L" {
                    let recoveryFactor = 0.65 + (Double(weekOffset) * 0.04) // gradual recovery
                    strength *= min(0.95, recoveryFactor)
                }

                // Add natural variation based on consistency
                let variation = 1.0 - profile.consistency
                let randomFactor = 1.0 + Double.random(in: -variation...variation)
                strength *= randomFactor

                // Generate waveform based on pattern type
                let samples: [Double]
                let label: String

                switch profile.testPattern {
                case .athlete:
                    samples = explosiveAthlete(sampleRateHz: sampleRateHz, durationSec: testDuration, peakN: strength)
                    label = "Explosive \(config.side)-\(config.bodyPart) #\(rep)"

                case .rehabilitation:
                    samples = controlledRamp(sampleRateHz: sampleRateHz, durationSec: testDuration, peakN: strength, fatigueRate: profile.fatigueRate)
                    label = "Controlled \(config.side)-\(config.bodyPart) #\(rep)"

                case .elderly:
                    samples = gradualRamp(sampleRateHz: sampleRateHz, durationSec: testDuration, peakN: strength, fatigueRate: profile.fatigueRate)
                    label = "Steady \(config.side)-\(config.bodyPart) #\(rep)"

                case .injured:
                    samples = compensatedPattern(sampleRateHz: sampleRateHz, durationSec: testDuration, peakN: strength, isInjuredSide: config.side == "L")
                    label = "Test \(config.side)-\(config.bodyPart) #\(rep)"

                case .recovering:
                    samples = improvingPattern(sampleRateHz: sampleRateHz, durationSec: testDuration, peakN: strength, weekProgress: Double(weekOffset))
                    label = "Recovery \(config.side)-\(config.bodyPart) #\(rep)"

                case .chronic:
                    samples = inconsistentPlateau(sampleRateHz: sampleRateHz, durationSec: testDuration, peakN: strength, fatigueRate: profile.fatigueRate)
                    label = "Sustained \(config.side)-\(config.bodyPart) #\(rep)"
                }

                let test = Test(
                    sessionId: session.id,
                    deviceId: device.id,
                    startedAt: testStart,
                    endedAt: testStart.addingTimeInterval(Double(testDuration)),
                    label: label,
                    bodyPart: config.bodyPart,
                    side: config.side
                )

                try await testsRepo.create(test)
                try await seedSamples(for: test.id, start: testStart, testsRepo: testsRepo, valuesN: samples, sampleRateHz: sampleRateHz)

                // Space tests 90 seconds apart
                testStart = testStart.addingTimeInterval(Double(testDuration + 90))
            }
        }
    }

    // MARK: - Waveform Generators

    /// Explosive pattern - very fast rise to peak (< 300ms), typical of athletes
    private func explosiveAthlete(sampleRateHz: Double, durationSec: Int, peakN: Double) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)

        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            let v: Double
            if t < 0.15 {
                // Very rapid rise
                v = peakN * pow(t / 0.15, 0.7)
            } else if t < 0.4 {
                // Quick peak
                v = peakN
            } else {
                // Rapid drop off
                v = peakN * exp(-(t - 0.4) / 0.25)
            }
            // Add small tremor
            let tremor = peakN * 0.015 * sin(t * 2.0 * .pi * 12.0)
            out.append(max(0, v + tremor))
        }
        return out
    }

    /// Controlled ramp - typical rehabilitation pattern
    private func controlledRamp(sampleRateHz: Double, durationSec: Int, peakN: Double, fatigueRate: Double) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)

        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            let v: Double
            if t < 1.2 {
                // Controlled rise
                v = peakN * (t / 1.2)
            } else if t < 2.5 {
                // Hold near peak
                v = peakN * (1.0 - fatigueRate * (t - 1.2) / 2.0)
            } else {
                // Controlled descent
                v = peakN * (1.0 - fatigueRate) * exp(-(t - 2.5) / 1.0)
            }
            out.append(max(0, v))
        }
        return out
    }

    /// Gradual ramp - elderly or cautious patients
    private func gradualRamp(sampleRateHz: Double, durationSec: Int, peakN: Double, fatigueRate: Double) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)

        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            let v: Double
            if t < 2.0 {
                // Slow, cautious rise
                v = peakN * pow(t / 2.0, 1.3)
            } else if t < 3.0 {
                // Brief peak with fatigue
                let fade = 1.0 - fatigueRate * (t - 2.0)
                v = peakN * fade
            } else {
                // Gradual decline
                v = peakN * (1.0 - fatigueRate) * exp(-(t - 3.0) / 0.8)
            }
            // Add more tremor for elderly
            let tremor = peakN * 0.04 * sin(t * 2.0 * .pi * 8.0)
            out.append(max(0, v + tremor))
        }
        return out
    }

    /// Compensated pattern - shows guarding or compensation
    private func compensatedPattern(sampleRateHz: Double, durationSec: Int, peakN: Double, isInjuredSide: Bool) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)

        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            var v: Double
            if t < 0.8 {
                v = peakN * (t / 0.8)
            } else if t < 1.5 {
                v = peakN
            } else {
                v = peakN * exp(-(t - 1.5) / 1.2)
            }

            // Injured side shows more hesitation and inconsistency
            if isInjuredSide {
                let hesitation = 0.08 * sin(t * 2.0 * .pi * 3.5)
                v *= (1.0 + hesitation)
            }

            out.append(max(0, v))
        }
        return out
    }

    /// Improving pattern - shows week-over-week progress
    private func improvingPattern(sampleRateHz: Double, durationSec: Int, peakN: Double, weekProgress: Double) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)

        // Earlier weeks have more struggle, later weeks are smoother
        let smoothness = min(0.95, 0.6 + weekProgress * 0.05)

        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            let v: Double
            if t < 1.0 {
                v = peakN * pow(t, 1.0 / smoothness)
            } else if t < 2.5 {
                v = peakN
            } else {
                v = peakN * exp(-(t - 2.5) / 1.0)
            }

            // Add noise that decreases with progress
            let noise = peakN * (0.05 - weekProgress * 0.005) * sin(t * 2.0 * .pi * 10.0)
            out.append(max(0, v + noise))
        }
        return out
    }

    /// Inconsistent plateau - chronic pain, hard to maintain force
    private func inconsistentPlateau(sampleRateHz: Double, durationSec: Int, peakN: Double, fatigueRate: Double) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)

        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            let v: Double
            if t < 1.5 {
                v = peakN * (t / 1.5)
            } else {
                // Struggling to maintain with wavering
                let baseline = peakN * (1.0 - fatigueRate * (t - 1.5) / 2.0)
                let waver = peakN * 0.12 * sin(t * 2.0 * .pi * 2.3)
                v = baseline + waver
            }
            out.append(max(0, v))
        }
        return out
    }

    // MARK: - Helpers

    private func date(year: Int, month: Int, day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return Calendar.current.date(from: components) ?? Date()
    }

    private func seedSamples(for testId: Identifier, start: Date, testsRepo: TestsRepository, valuesN: [Double], sampleRateHz: Double) async throws {
        let startMs = Int64(start.timeIntervalSince1970 * 1000.0)
        let chunk = 500
        var idx = 0
        var currentStartMs = startMs

        while idx < valuesN.count {
            let end = min(idx + chunk, valuesN.count)
            let slice = Array(valuesN[idx..<end])
            let mN: [Int32] = slice.map { Int32(($0 * 1000.0).rounded()) }
            guard let first = mN.first else { break }

            var deltas: [Int32] = []
            deltas.reserveCapacity(max(0, mN.count - 1))
            for j in 1..<mN.count {
                deltas.append(mN[j] - mN[j - 1])
            }

            let batch = SampleBatch(testId: testId, startTimeMs: currentStartMs, sampleRateHz: sampleRateHz, firstForce_mN: first, deltaForces_mN: deltas)
            try await testsRepo.append(samples: batch, to: testId)

            currentStartMs += Int64(Double(mN.count) * (1000.0 / sampleRateHz))
            idx = end
        }
    }

    public func seed(stack: CoreDataStack) async throws {
        let patients = PatientsCoreDataRepository(stack: stack)
        let sessions = SessionsCoreDataRepository(stack: stack)
        let tests = TestsCoreDataRepository(stack: stack)
        try await seedRealisticData(patientsRepo: patients, sessionsRepo: sessions, testsRepo: tests)
    }
}
