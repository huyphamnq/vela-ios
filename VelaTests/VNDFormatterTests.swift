import XCTest
@testable import Vela

final class VNDFormatterTests: XCTestCase {
    func testFullFormatting() {
        XCTAssertEqual(VNDFormatter.format(420_000), "420.000 ₫")
        XCTAssertEqual(VNDFormatter.format(-55_000), "-55.000 ₫")
        XCTAssertEqual(VNDFormatter.format(22_000_000, showPlus: true), "+22.000.000 ₫")
        XCTAssertEqual(VNDFormatter.format(0), "0 ₫")
    }

    func testCompactFormatting() {
        XCTAssertEqual(VNDFormatter.formatCompact(3_780_000), "3,78tr")
        XCTAssertEqual(VNDFormatter.formatCompact(285_000), "285k")
        XCTAssertEqual(VNDFormatter.formatCompact(45_000), "45k")
        XCTAssertEqual(VNDFormatter.formatCompact(35_000_000), "35tr")
    }

    func testParseAmount() {
        XCTAssertEqual(VNDFormatter.parseAmount("45k"), 45_000)
        XCTAssertEqual(VNDFormatter.parseAmount("1,2tr"), 1_200_000)
        XCTAssertEqual(VNDFormatter.parseAmount("420.000"), 420_000)
        XCTAssertEqual(VNDFormatter.parseAmount("650,000 VND"), 650_000)
        XCTAssertNil(VNDFormatter.parseAmount(""))
        XCTAssertNil(VNDFormatter.parseAmount("abc"))
    }

    func testParseSignedAmount() {
        XCTAssertEqual(VNDFormatter.parseSignedAmount("-2tr"), -2_000_000)
        XCTAssertEqual(VNDFormatter.parseSignedAmount("-500k"), -500_000)
        XCTAssertEqual(VNDFormatter.parseSignedAmount("-150.000"), -150_000)
        XCTAssertEqual(VNDFormatter.parseSignedAmount("+1tr"), 1_000_000)
        XCTAssertEqual(VNDFormatter.parseSignedAmount("0"), 0)
        XCTAssertEqual(VNDFormatter.parseSignedAmount("-0"), 0)
        XCTAssertNil(VNDFormatter.parseSignedAmount("-"))
        XCTAssertNil(VNDFormatter.parseSignedAmount("--500k"))
        XCTAssertNil(VNDFormatter.parseSignedAmount("abc"))
    }
}
