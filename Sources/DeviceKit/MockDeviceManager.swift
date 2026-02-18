import Foundation
import Domain

@available(macOS 12.0, *)
public actor MockDeviceManager: @preconcurrency DeviceManaging {
    private var subject: AsyncStream<FETPacket>.Continuation!
    public private(set) var packets: AsyncStream<FETPacket>
    private var isRunning = false
    private var calibration: Calibration?

    public init() {
        var cont: AsyncStream<FETPacket>.Continuation!
        self.packets = AsyncStream<FETPacket> { c in cont = c }
        self.subject = cont
    }

    public func startScan() async {}
    public func stopScan() async {}
    public func connect(to identifier: UUID) async throws { }
    public func disconnect() async { isRunning = false }
    public func setCalibration(_ calibration: Calibration?) { self.calibration = calibration }

    public func loadAndReplayCSV(url: URL, jitterMs: Int = 0, dropEveryN: Int? = nil) async throws {
        let data = try String(contentsOf: url)
        let lines = data.split(separator: "\n")
        var idx: UInt32 = 0
        isRunning = true
        for (lineNo, line) in lines.enumerated() {
            if let n = dropEveryN, n > 0, (lineNo + 1) % n == 0 { continue }
            let parts = line.split(separator: ",")
            guard parts.count >= 3 else { continue }
            let ts = UInt32(parts[0]) ?? 0
            let forceN = Double(parts[1]) ?? 0
            let status = UInt16(parts[2]) ?? 0
            let force_mN = Int32((forceN * 1000).rounded())
            // Build binary payload and CRC
            var payload = Data()
            var tsLE = ts.littleEndian
            var fLE = force_mN.littleEndian
            var idxLE = idx.littleEndian
            var statusLE = status.littleEndian
            withUnsafeBytes(of: &tsLE) { payload.append(contentsOf: $0) }
            withUnsafeBytes(of: &fLE) { payload.append(contentsOf: $0) }
            withUnsafeBytes(of: &idxLE) { payload.append(contentsOf: $0) }
            withUnsafeBytes(of: &statusLE) { payload.append(contentsOf: $0) }
            let crc = CRC16.ibm(payload)
            var crcLE = crc.littleEndian
            var frame = payload
            withUnsafeBytes(of: &crcLE) { frame.append(contentsOf: $0) }
            if let packet = try? parseFETPacket(frame) {
                if let cal = calibration {
                    let rawN = Double(packet.force_mN) / 1000.0
                    let a = cal.quadratic ?? 0.0
                    let b = cal.slope
                    let c = cal.intercept
                    let correctedN = (a * rawN * rawN) + (b * rawN) + c
                    let corrected_mN = Int32((correctedN * 1000.0).rounded())
                    let corrected = FETPacket(timestampMs: packet.timestampMs, force_mN: corrected_mN, sampleIdx: packet.sampleIdx, statusBits: packet.statusBits, crc: packet.crc)
                    subject.yield(corrected)
                } else {
                    subject.yield(packet)
                }
            }
            idx &+= 1
            // 200 Hz cadence = 5ms per packet + optional jitter
            let base = 5_000
            let jitter = jitterMs > 0 ? Int.random(in: -jitterMs...jitterMs) * 1_000 : 0
            try await Task.sleep(nanoseconds: UInt64(max(0, base + jitter)))
            if !isRunning { break }
        }
    }
}
