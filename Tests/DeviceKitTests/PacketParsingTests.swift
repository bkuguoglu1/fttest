import XCTest
@testable import DeviceKit

final class PacketParsingTests: XCTestCase {
    func testCRC16IBM() {
        let data = Data([0x01, 0x02, 0x03, 0x04])
        let crc = CRC16.ibm(data)
        XCTAssertEqual(crc, 0x2BA1) // known value for test vector
    }

    func testParseFETPacket() throws {
        var payload = Data()
        var ts = UInt32(123).littleEndian
        var force = Int32(456).littleEndian
        var idx = UInt32(7).littleEndian
        var status = UInt16(0x00FF).littleEndian
        withUnsafeBytes(of: &ts) { payload.append(contentsOf: $0) }
        withUnsafeBytes(of: &force) { payload.append(contentsOf: $0) }
        withUnsafeBytes(of: &idx) { payload.append(contentsOf: $0) }
        withUnsafeBytes(of: &status) { payload.append(contentsOf: $0) }
        let crc = CRC16.ibm(payload)
        var frame = payload
        var crcLE = crc.littleEndian
        withUnsafeBytes(of: &crcLE) { frame.append(contentsOf: $0) }
        let pkt = try parseFETPacket(frame)
        XCTAssertEqual(pkt.timestampMs, 123)
        XCTAssertEqual(pkt.force_mN, 456)
        XCTAssertEqual(pkt.sampleIdx, 7)
        XCTAssertEqual(pkt.statusBits, 0x00FF)
        XCTAssertEqual(pkt.crc, crc)
    }

    func testParseForceBeaconManufacturerData() throws {
        // [company=0xFFFF][device=0x1234][seq=0x0102][status=0x04][raw=-10][force_g=12345]
        let frame = Data([
            0xFF, 0xFF,
            0x34, 0x12,
            0x02, 0x01,
            0x04,
            0xF6, 0xFF, 0xFF, 0xFF,
            0x39, 0x30, 0x00, 0x00
        ])

        let parsed = try parseForceBeaconManufacturerData(frame, expectedCompanyID: 0xFFFF, expectedDeviceID: 0x1234)
        XCTAssertEqual(parsed.companyID, 0xFFFF)
        XCTAssertEqual(parsed.deviceID, 0x1234)
        XCTAssertEqual(parsed.sequence, 0x0102)
        XCTAssertEqual(parsed.status, 0x04)
        XCTAssertEqual(parsed.rawCounts, -10)
        XCTAssertEqual(parsed.force_g, 12_345)
    }

    func testParseForceBeaconManufacturerDataRejectsCompanyMismatch() {
        let frame = Data([
            0xFF, 0xFF,
            0x34, 0x12,
            0x00, 0x00,
            0x00,
            0x00, 0x00, 0x00, 0x00,
            0x00, 0x00, 0x00, 0x00
        ])

        XCTAssertThrowsError(try parseForceBeaconManufacturerData(frame, expectedCompanyID: 0x004C)) { error in
            guard case ForceBeaconParsingError.companyMismatch = error else {
                XCTFail("Expected ForceBeaconParsingError.companyMismatch, got \(error)")
                return
            }
        }
    }
}
