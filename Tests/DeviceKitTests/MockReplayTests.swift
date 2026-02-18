import XCTest
@testable import DeviceKit

final class MockReplayTests: XCTestCase {
    func testMockReplayParsesFrames() async throws {
        let csv = """
0,0.010,0
5,0.012,0
10,0.011,0
"""
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("fet_fixture.csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)

        let mock = MockDeviceManager()
        let packets = await mock.packets
        let task = Task<[FETPacket], Never> {
            var received: [FETPacket] = []
            for await pkt in packets.prefix(3) {
                received.append(pkt)
            }
            return received
        }
        try await mock.loadAndReplayCSV(url: url, jitterMs: 0, dropEveryN: nil)
        let received = await task.value
        XCTAssertEqual(received.count, 3)
        XCTAssertEqual(received[0].timestampMs, 0)
        XCTAssertEqual(received[1].timestampMs, 5)
        XCTAssertEqual(received[2].timestampMs, 10)
    }
}
