import Foundation

public enum PacketParsingError: Error { case length, crcMismatch }

public enum ForceBeaconParsingError: Error { case length, companyMismatch, deviceMismatch }

public struct ForceBeaconAdvertisement: Sendable, Equatable {
    public let companyID: UInt16
    public let deviceID: UInt16
    public let sequence: UInt16
    public let status: UInt8
    public let rawCounts: Int32
    public let force_g: Int32

    public init(companyID: UInt16, deviceID: UInt16, sequence: UInt16, status: UInt8, rawCounts: Int32, force_g: Int32) {
        self.companyID = companyID
        self.deviceID = deviceID
        self.sequence = sequence
        self.status = status
        self.rawCounts = rawCounts
        self.force_g = force_g
    }
}

public func parseFETPacket(_ data: Data) throws -> FETPacket {
    // Expected layout: timestampMs(4) | force_mN(4) | sampleIdx(4) | status(2) | crc(2)
    guard data.count == 16 else { throw PacketParsingError.length }
    let payload = data.prefix(14)
    let crcCalc = CRC16.ibm(payload)
    let crc = data.readUInt16LE(at: 14)
    guard crcCalc == crc else { throw PacketParsingError.crcMismatch }

    let ts = data.readUInt32LE(at: 0)
    let force = data.readInt32LE(at: 4)
    let idx = data.readUInt32LE(at: 8)
    let status = data.readUInt16LE(at: 12)
    return FETPacket(timestampMs: ts, force_mN: force, sampleIdx: idx, statusBits: status, crc: crc)
}

public func parseForceBeaconManufacturerData(
    _ data: Data,
    expectedCompanyID: UInt16? = nil,
    expectedDeviceID: UInt16? = nil
) throws -> ForceBeaconAdvertisement {
    // Layout: companyID(2) | deviceID(2) | seq(2) | status(1) | rawCounts(4) | force_g(4)
    guard data.count == 15 else { throw ForceBeaconParsingError.length }
    let companyID = data.readUInt16LE(at: 0)
    let deviceID = data.readUInt16LE(at: 2)
    let sequence = data.readUInt16LE(at: 4)
    let status = data[6]
    let rawCounts = data.readInt32LE(at: 7)
    let force_g = data.readInt32LE(at: 11)

    if let expectedCompanyID, companyID != expectedCompanyID {
        throw ForceBeaconParsingError.companyMismatch
    }
    if let expectedDeviceID, deviceID != expectedDeviceID {
        throw ForceBeaconParsingError.deviceMismatch
    }

    return ForceBeaconAdvertisement(
        companyID: companyID,
        deviceID: deviceID,
        sequence: sequence,
        status: status,
        rawCounts: rawCounts,
        force_g: force_g
    )
}

private extension Data {
    func readUInt16LE(at offset: Int) -> UInt16 {
        UInt16(self[offset]) | (UInt16(self[offset + 1]) << 8)
    }

    func readUInt32LE(at offset: Int) -> UInt32 {
        UInt32(self[offset])
        | (UInt32(self[offset + 1]) << 8)
        | (UInt32(self[offset + 2]) << 16)
        | (UInt32(self[offset + 3]) << 24)
    }

    func readInt32LE(at offset: Int) -> Int32 {
        Int32(bitPattern: readUInt32LE(at: offset))
    }
}
