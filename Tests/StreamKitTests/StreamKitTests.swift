import XCTest
@testable import StreamKit

final class StreamKitTests: XCTestCase {
    func testBufferInit() {
        _ = StreamBuffer<Int>()
    }
}
