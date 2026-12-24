import XCTest
@testable import Vela

final class VelaSmokeTests: XCTestCase {
    func testBundleConfiguration() {
        let bundleID = Bundle.main.bundleIdentifier
        XCTAssertNotNil(bundleID)
    }
}
