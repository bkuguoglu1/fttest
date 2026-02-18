import XCTest
@testable import Persistence

final class PersistenceTests: XCTestCase {
    func testProtocol() {
        struct Repo: PatientRepository { func save(_ patient: String) throws {} }
        _ = Repo()
    }
}
