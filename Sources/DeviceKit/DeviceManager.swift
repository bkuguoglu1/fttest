import Foundation
import CoreBluetooth
import Domain

@available(macOS 12.0, *)
public protocol DeviceManaging: Sendable {
    var packets: AsyncStream<FETPacket> { get }
    func startScan() async
    func stopScan() async
    func connect(to identifier: UUID) async throws
    func disconnect() async
    func setCalibration(_ calibration: Calibration?) async
}

@available(macOS 12.0, *)
public actor DeviceManager: NSObject, @preconcurrency DeviceManaging {
    private var central: CBCentralManager!
    private var subject: AsyncStream<FETPacket>.Continuation!
    public private(set) var packets: AsyncStream<FETPacket>
    private var calibration: Calibration?
    private var isScanRequested = false
    private var isScanning = false
    private var sequenceStateByPeripheral: [UUID: SequenceState] = [:]
    private let streamStartUptimeNs: UInt64 = DispatchTime.now().uptimeNanoseconds

    private static let companyID: UInt16 = 0xFFFF
    private static let milliNewtonPerGram = 9.80665

    public override init() {
        var cont: AsyncStream<FETPacket>.Continuation!
        self.packets = AsyncStream<FETPacket> { c in cont = c }
        self.subject = cont
        super.init()
        self.central = CBCentralManager(delegate: self, queue: nil)
    }

    public func startScan() async {
        isScanRequested = true
        startScanIfPossible()
    }

    public func stopScan() async {
        isScanRequested = false
        guard isScanning else { return }
        central.stopScan()
        isScanning = false
        sequenceStateByPeripheral.removeAll()
    }

    public func connect(to identifier: UUID) async throws {
        // Force beacon mode is intentionally non-connectable.
        _ = identifier
    }

    public func disconnect() async {
        await stopScan()
    }

    public func setCalibration(_ calibration: Calibration?) {
        self.calibration = calibration
    }

    private func startScanIfPossible() {
        guard isScanRequested, !isScanning, central.state == .poweredOn else { return }
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
        isScanning = true
    }

    // Actor-isolated helper
    private func enqueue(packet: FETPacket) {
        // Apply calibration if available: convert raw mN (assumed) via linear/quadratic terms
        if let cal = calibration {
            // interpret input as N; adjust using cal (ax^2 + bx + c) where a=quadratic, b=slope, c=intercept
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

    private func handleStateUpdate(_ state: CBManagerState) {
        if state == .poweredOn {
            startScanIfPossible()
            return
        }
        isScanning = false
        sequenceStateByPeripheral.removeAll()
    }

    private func handleAdvertisement(peripheralID: UUID, data: Data) {
        guard
            let beacon = try? parseForceBeaconManufacturerData(
                data,
                expectedCompanyID: Self.companyID
            )
        else { return }

        let nowMs = (DispatchTime.now().uptimeNanoseconds &- streamStartUptimeNs) / 1_000_000
        var sequenceState = sequenceStateByPeripheral[peripheralID] ?? SequenceState()
        guard let sampleIdx = sequenceState.accept(sequence: beacon.sequence, nowMs: nowMs) else { return }
        sequenceStateByPeripheral[peripheralID] = sequenceState

        let timestampMs = UInt32(truncatingIfNeeded: nowMs)
        let force_mN = Int32((Double(beacon.force_g) * Self.milliNewtonPerGram).rounded())

        enqueue(
            packet: FETPacket(
                timestampMs: timestampMs,
                force_mN: force_mN,
                sampleIdx: sampleIdx,
                statusBits: UInt16(beacon.status),
                crc: 0
            )
        )
    }
}

@available(macOS 12.0, *)
extension DeviceManager: CBCentralManagerDelegate {
    public nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        Task { [weak self] in
            guard let self else { return }
            await self.handleStateUpdate(state)
        }
    }

    public nonisolated func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        guard let manufacturerData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data else { return }
        let peripheralID = peripheral.identifier
        Task { [weak self] in
            guard let self else { return }
            await self.handleAdvertisement(peripheralID: peripheralID, data: manufacturerData)
        }
    }
}

private struct SequenceState: Sendable {
    private(set) var wraps: UInt32 = 0
    private(set) var lastSequence: UInt16?
    private(set) var lastReceiveMs: UInt64?

    mutating func accept(sequence: UInt16, nowMs: UInt64) -> UInt32? {
        if let lastSequence {
            if sequence == lastSequence { return nil } // duplicate packet
            if sequence < lastSequence {
                if (lastSequence - sequence) > 0x8000 {
                    wraps &+= 1 // 16-bit sequence rollover
                } else {
                    // Treat backward sequence after a pause as sender reset; otherwise drop as stale.
                    let elapsedMs = nowMs &- (lastReceiveMs ?? nowMs)
                    if elapsedMs > 2_000 {
                        wraps = 0
                    } else {
                        return nil
                    }
                }
            }
        }

        self.lastSequence = sequence
        self.lastReceiveMs = nowMs
        return (wraps << 16) | UInt32(sequence)
    }
}
