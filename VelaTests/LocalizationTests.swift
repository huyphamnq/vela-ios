import XCTest
@testable import Vela

final class LocalizationTests: XCTestCase {
    private var previousValue: String?

    override func setUp() {
        super.setUp()
        previousValue = UserDefaults.standard.string(forKey: L10n.storageKey)
    }

    override func tearDown() {
        if let previousValue {
            UserDefaults.standard.set(previousValue, forKey: L10n.storageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: L10n.storageKey)
        }
        super.tearDown()
    }

    @MainActor
    func testLanguageStoreSwitchingAndHelpers() {
        let store = LanguageStore.shared
        store.selection = .vi
        XCTAssertFalse(L10n.isEnglish)
        XCTAssertEqual(L10n.t("Tổng quan", en: "Overview"), "Tổng quan")
        XCTAssertEqual(L10n.categoryName("Ăn uống"), "Ăn uống")
        XCTAssertEqual(L10n.walletDisplayName("Ngân hàng"), "Ngân hàng")

        store.toggleQuickLanguage()
        XCTAssertEqual(store.selection, .en)
        XCTAssertTrue(L10n.isEnglish)
        XCTAssertEqual(L10n.t("Tổng quan", en: "Overview"), "Overview")
        XCTAssertEqual(L10n.categoryName("Ăn uống"), "Food & Dining")
        XCTAssertEqual(L10n.walletDisplayName("Ngân hàng"), "Bank")
        XCTAssertEqual(L10n.walletDisplayName("Custom Wallet"), "Custom Wallet")
    }
}
