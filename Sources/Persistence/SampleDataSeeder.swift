import Foundation
import Domain

@available(macOS 10.15, *)
public struct SampleDataSeeder {
    public init() {}

    public func seed(patientsRepo: PatientsRepository, sessionsRepo: SessionsRepository, testsRepo: TestsRepository) async throws {
        // Patients
        let patients: [Patient] = [
            Patient(givenName: "Ada", familyName: "Lovelace", notes: "Runner"),
            Patient(givenName: "Marie", familyName: "Curie", notes: "Chemist"),
            Patient(givenName: "Nikola", familyName: "Tesla", notes: "Engineer"),
            Patient(givenName: "Alan", familyName: "Turing", notes: "Mathematician")
        ]
        try await withThrowingTaskGroup(of: Void.self) { group in
            for p in patients { group.addTask { try await patientsRepo.create(p) } }
            try await group.waitForAll()
        }

        // Sessions per patient (spread across time)
        var sessionsByPatient: [Identifier: [Session]] = [:]
        for p in patients {
            let now = Date()
            let sess: [Session] = [
                Session(patientId: p.id, date: now.addingTimeInterval(-7 * 24 * 3600)),
                Session(patientId: p.id, date: now.addingTimeInterval(-3 * 24 * 3600)),
                Session(patientId: p.id, date: now.addingTimeInterval(-1 * 24 * 3600))
            ]
            for s in sess { try await sessionsRepo.create(s) }
            sessionsByPatient[p.id] = sess
        }

        // Body parts and sides
        let bodyParts = ["Arm", "Leg"]
        let sides = ["L", "R"]

        // Create multiple tests per session with varied waveforms
        for p in patients {
            guard let sessions = sessionsByPatient[p.id] else { continue }
            for (si, session) in sessions.enumerated() {
                // Start at session.date and space tests by 2 minutes
                var start = session.date
                for ti in 0..<6 { // 6 tests per session
                    let part = bodyParts[(si + ti) % bodyParts.count]
                    let side = sides[(ti % 2)]
                    let patternIndex = (si + ti) % 6
                    let durationSec: Int = [4, 5, 6, 8, 10, 12][patternIndex]
                    let peakN: Double = [0.8, 1.0, 1.2, 1.5, 1.8, 2.0][(si + ti) % 6]
                    let srHz: Double = [100.0, 200.0, 500.0][(ti % 3)]

                    let labelPrefix: String
                    let series: [Double]
                    switch patternIndex {
                    case 0:
                        labelPrefix = "RampHoldDecay"
                        series = rampHoldDecay(sampleRateHz: srHz, durationSec: durationSec, peakN: peakN)
                    case 1:
                        labelPrefix = "Explosive"
                        series = explosive(sampleRateHz: srHz, durationSec: durationSec, peakN: peakN)
                    case 2:
                        labelPrefix = "Plateau"
                        series = plateau(sampleRateHz: srHz, durationSec: durationSec, peakN: peakN)
                    case 3:
                        labelPrefix = "Fatigue"
                        series = fatigue(sampleRateHz: srHz, durationSec: durationSec, peakN: peakN)
                    case 4:
                        labelPrefix = "Pulses"
                        series = pulses(sampleRateHz: srHz, durationSec: durationSec, peakN: peakN, numPulses: max(3, durationSec / 2), dutyCycle: 0.35)
                    default:
                        labelPrefix = "Staircase"
                        series = staircase(sampleRateHz: srHz, durationSec: durationSec, maxN: peakN, steps: min(6, durationSec))
                    }

                    let label = "\(labelPrefix) \(side)-\(part)"
                    let test = Test(sessionId: session.id, deviceId: UUID(), startedAt: start, endedAt: start.addingTimeInterval(TimeInterval(durationSec)), label: label, bodyPart: part, side: side)
                    try await testsRepo.create(test)
                    try await seedSamples(for: test.id, start: start, testsRepo: testsRepo, valuesN: series, sampleRateHz: srHz)

                    start = start.addingTimeInterval(TimeInterval(durationSec + 120)) // next test 2 minutes later
                }

                // Add a noisy drift trial per session to test smoothing
                let driftLabel = "DriftNoise R-\(bodyParts[si % bodyParts.count])"
                let driftSeries = noisyDrift(sampleRateHz: 200.0, durationSec: 10, baseN: 0.6, driftPerSec: 0.02, noiseAmplitude: 0.06, spikeEverySec: 3)
                let driftTest = Test(sessionId: session.id, deviceId: UUID(), startedAt: start, endedAt: start.addingTimeInterval(10), label: driftLabel, bodyPart: bodyParts[si % bodyParts.count], side: "R")
                try await testsRepo.create(driftTest)
                try await seedSamples(for: driftTest.id, start: start, testsRepo: testsRepo, valuesN: driftSeries, sampleRateHz: 200.0)
            }
        }
    }

    public func seed(stack: CoreDataStack) async throws {
        let patients = PatientsCoreDataRepository(stack: stack)
        let sessions = SessionsCoreDataRepository(stack: stack)
        let tests = TestsCoreDataRepository(stack: stack)
        try await seed(patientsRepo: patients, sessionsRepo: sessions, testsRepo: tests)
    }

    // MARK: - Waveform generators

    private func rampHoldDecay(sampleRateHz: Double, durationSec: Int, peakN: Double) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)
        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            let v: Double
            if t < 1.0 {
                v = peakN * (t / 1.0)
            } else if t < 2.0 {
                v = peakN
            } else {
                v = peakN * exp(-(t - 2.0) / 1.5)
            }
            out.append(max(0, v))
        }
        return out
    }

    private func explosive(sampleRateHz: Double, durationSec: Int, peakN: Double) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)
        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            let v: Double
            if t < 0.2 {
                v = peakN * (t / 0.2)
            } else {
                v = max(0, peakN * exp(-(t - 0.2) / 0.3))
            }
            out.append(v)
        }
        return out
    }

    private func plateau(sampleRateHz: Double, durationSec: Int, peakN: Double) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)
        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            var v: Double
            if t < 0.5 {
                v = peakN * (t / 0.5)
            } else {
                // hold plateau with slight +/- 3% noise
                let noise = (sin(t * 6.28) * 0.03 * peakN)
                v = max(0, peakN + noise)
            }
            out.append(v)
        }
        return out
    }

    private func fatigue(sampleRateHz: Double, durationSec: Int, peakN: Double) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)
        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            let decay = max(0.0, 1.0 - t / Double(durationSec))
            let oscillation = 0.1 * peakN * sin(t * 2 * .pi * 1.2)
            let v = max(0, (peakN * decay) + oscillation)
            out.append(v)
        }
        return out
    }

    private func pulses(sampleRateHz: Double, durationSec: Int, peakN: Double, numPulses: Int, dutyCycle: Double) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out = Array(repeating: 0.0, count: total)
        let period = Double(durationSec) / Double(numPulses)
        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            let phase = t.truncatingRemainder(dividingBy: period)
            let onTime = dutyCycle * period
            let v: Double
            if phase < onTime {
                // quick ramp up then decay within the on-time
                let local = phase / onTime
                v = peakN * (local < 0.3 ? (local / 0.3) : exp(-(local - 0.3) / 0.3))
            } else {
                v = 0
            }
            out[i] = max(0, v)
        }
        return out
    }

    private func staircase(sampleRateHz: Double, durationSec: Int, maxN: Double, steps: Int) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)
        let stepDur = Double(durationSec) / Double(max(1, steps))
        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            let level = min(maxN, maxN * floor(t / stepDur) / Double(max(1, steps - 1)))
            let noise = (Double.random(in: -0.02...0.02) * maxN)
            out.append(max(0, level + noise))
        }
        return out
    }

    private func noisyDrift(sampleRateHz: Double, durationSec: Int, baseN: Double, driftPerSec: Double, noiseAmplitude: Double, spikeEverySec: Int) -> [Double] {
        let total = Int(sampleRateHz * Double(durationSec))
        var out: [Double] = []
        out.reserveCapacity(total)
        for i in 0..<total {
            let t = Double(i) / sampleRateHz
            var v = max(0, baseN + driftPerSec * t)
            v += Double.random(in: -noiseAmplitude...noiseAmplitude)
            if spikeEverySec > 0 && (Int(t) % spikeEverySec == 0) && (i % Int(sampleRateHz)) == 0 {
                v += noiseAmplitude * 3 // occasional spike
            }
            out.append(max(0, v))
        }
        return out
    }

    // MARK: - Seeding helpers

    private func seedSamples(for testId: Identifier, start: Date, testsRepo: TestsRepository, peakN: Double, durationSec: Int) async throws {
        let sampleRateHz = 200.0
        let valuesN = rampHoldDecay(sampleRateHz: sampleRateHz, durationSec: durationSec, peakN: peakN)
        try await seedSamples(for: testId, start: start, testsRepo: testsRepo, valuesN: valuesN, sampleRateHz: sampleRateHz)
    }

    private func seedExplosive(for testId: Identifier, start: Date, testsRepo: TestsRepository, peakN: Double, durationSec: Int) async throws {
        let sampleRateHz = 200.0
        let valuesN = explosive(sampleRateHz: sampleRateHz, durationSec: durationSec, peakN: peakN)
        try await seedSamples(for: testId, start: start, testsRepo: testsRepo, valuesN: valuesN, sampleRateHz: sampleRateHz)
    }

    private func seedPlateau(for testId: Identifier, start: Date, testsRepo: TestsRepository, peakN: Double, durationSec: Int) async throws {
        let sampleRateHz = 200.0
        let valuesN = plateau(sampleRateHz: sampleRateHz, durationSec: durationSec, peakN: peakN)
        try await seedSamples(for: testId, start: start, testsRepo: testsRepo, valuesN: valuesN, sampleRateHz: sampleRateHz)
    }

    private func seedFatigue(for testId: Identifier, start: Date, testsRepo: TestsRepository, peakN: Double, durationSec: Int) async throws {
        let sampleRateHz = 200.0
        let valuesN = fatigue(sampleRateHz: sampleRateHz, durationSec: durationSec, peakN: peakN)
        try await seedSamples(for: testId, start: start, testsRepo: testsRepo, valuesN: valuesN, sampleRateHz: sampleRateHz)
    }

    private func seedSamples(for testId: Identifier, start: Date, testsRepo: TestsRepository, valuesN: [Double], sampleRateHz: Double) async throws {
        let startMs = Int64(start.timeIntervalSince1970 * 1000.0)
        // Convert to mN Int32 series and delta-encode into several batches (e.g., 500 samples per batch)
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
            for j in 1..<mN.count { deltas.append(mN[j] - mN[j - 1]) }
            let batch = SampleBatch(testId: testId, startTimeMs: currentStartMs, sampleRateHz: sampleRateHz, firstForce_mN: first, deltaForces_mN: deltas)
            try await testsRepo.append(samples: batch, to: testId)
            // Advance time for next batch
            currentStartMs += Int64(Double(mN.count) * (1000.0 / sampleRateHz))
            idx = end
        }
    }
}
