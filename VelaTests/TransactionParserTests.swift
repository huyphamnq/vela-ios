import XCTest
@testable import Vela

final class TransactionParserTests: XCTestCase {
    private let parser = VietnameseRegexParser()

    func testQuickNaturalLanguageInputs() {
        let coffee = parser.parseSync(text: "cà phê sáng 45k")
        XCTAssertEqual(coffee.amount, 45_000)
        XCTAssertEqual(coffee.note, "Cà phê sáng")
        XCTAssertEqual(coffee.type, .expense)
        XCTAssertEqual(coffee.suggestedCategoryName, "Ăn uống")

        let gas = parser.parseSync(text: "đổ xăng 80k")
        XCTAssertEqual(gas.amount, 80_000)
        XCTAssertEqual(gas.suggestedCategoryName, "Di chuyển")

        let bonus = parser.parseSync(text: "nhận thưởng 2tr")
        XCTAssertEqual(bonus.amount, 2_000_000)
        XCTAssertEqual(bonus.type, .income)
        XCTAssertEqual(bonus.suggestedCategoryName, "Thưởng")

        let market = parser.parseSync(text: "siêu thị 320.000")
        XCTAssertEqual(market.amount, 320_000)
        XCTAssertEqual(market.suggestedCategoryName, "Mua sắm")
    }

    func testVietcombankOCRReceiptIgnoresNoiseAndZeroFee() {
        let ocr = """
        Chuyển khoản thành công
        Số tài khoản: 0071001234567
        Mã giao dịch: 2312202699123
        Ngày: 23/12/2026 14:32
        Phí: 0 VND
        Số tiền: - 650,000 VND
        Nội dung: Thanh toan tien dien EVN
        """
        let result = parser.parseSync(text: ocr)
        XCTAssertEqual(result.amount, 650_000)
        XCTAssertEqual(result.type, .expense)
        XCTAssertEqual(result.paymentMethod, .bankTransfer)
        XCTAssertEqual(result.suggestedCategoryName, "Hóa đơn & Nhà cửa")
        XCTAssertTrue(result.note.lowercased().contains("evn"))
    }

    func testTechcombankMBBankAndMoMoReceipts() {
        let tcb = """
        Techcombank
        Chuyển khoản thành công
        1.250.000 đ
        Nội dung: Tien nha thang 12
        """
        XCTAssertEqual(parser.parseSync(text: tcb).amount, 1_250_000)

        let mb = """
        MBBank
        +22,000,000 VND
        Nội dung: LUONG THANG 12
        """
        let mbResult = parser.parseSync(text: mb)
        XCTAssertEqual(mbResult.amount, 22_000_000)
        XCTAssertEqual(mbResult.type, .income)

        let momo = """
        MoMo
        Giao dịch thành công
        59.000đ
        iCloud+
        """
        let momoResult = parser.parseSync(text: momo)
        XCTAssertEqual(momoResult.amount, 59_000)
        XCTAssertEqual(momoResult.type, .expense)
        XCTAssertEqual(momoResult.note, "iCloud+")
    }

    func testReviewerRegressionCases() {
        let movie = parser.parseSync(text: "Vé phim CGV 200k")
        XCTAssertEqual(movie.amount, 200_000)
        XCTAssertEqual(movie.type, .expense)

        let annualFee = parser.parseSync(text: "Phí thường niên 300k")
        XCTAssertEqual(annualFee.amount, 300_000)
        XCTAssertEqual(annualFee.type, .expense)

        let busTicket = parser.parseSync(text: "Tiền vé xe 250k")
        XCTAssertEqual(busTicket.amount, 250_000)
        XCTAssertEqual(busTicket.type, .expense)

        let outgoing = parser.parseSync(text: "Chuyển đến: NGUYEN VAN A\nSố tiền: 500.000 VND\nSĐT: +84 912345678")
        XCTAssertEqual(outgoing.amount, 500_000)
        XCTAssertEqual(outgoing.type, .expense)

        let groupedK = parser.parseSync(text: "Học phí 1.000k")
        XCTAssertEqual(groupedK.amount, 1_000_000)
    }

    func testHybridParserFallsBackToOfflineHeuristic() async throws {
        struct FailingParser: TransactionParsingService {
            func parse(text: String, defaultMethod: PaymentMethod, referenceDate: Date, availableCategories: [String]) async throws -> ParsedTransaction {
                throw ParserError.invalidResponse
            }
        }

        let hybrid = HybridTransactionParser(
            appleParser: FailingParser(),
            fallbackParser: VietnameseRegexParser()
        )
        let result = try await hybrid.parse(
            text: "cà phê sáng 45k",
            defaultMethod: .bankTransfer,
            referenceDate: Date(),
            availableCategories: DefaultCategoryNames.all
        )
        XCTAssertEqual(result.amount, 45_000)
        XCTAssertEqual(result.source, .offlineHeuristic)
    }
}
