import Foundation

public struct FETPacket: Sendable, Equatable {
    public let timestampMs: UInt32
    public let force_mN: Int32
    public let sampleIdx: UInt32
    public let statusBits: UInt16
    public let crc: UInt16

    public init(timestampMs: UInt32, force_mN: Int32, sampleIdx: UInt32, statusBits: UInt16, crc: UInt16) {
        self.timestampMs = timestampMs
        self.force_mN = force_mN
        self.sampleIdx = sampleIdx
        self.statusBits = statusBits
        self.crc = crc
    }
}
