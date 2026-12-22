import Foundation
import XCTest
@testable import BalanceCore

final class CardMessageTests: XCTestCase {
    private let message = "OPLATA: 8.50 BYN KARTA #0000 DATA 01.05.2025 09:30:00 TEST MARKET>MINSK>BY MCC:5411 OSTATOK 900.00 BYN"

    func testPurchaseExcludesBalanceAndLocation() throws {
        let purchase = try XCTUnwrap(BankDraft.purchase(in: message))
        XCTAssertEqual(purchase.cents, 850)
        XCTAssertEqual(purchase.currency, "BYN")
        XCTAssertEqual(purchase.merchant, "TEST MARKET")
        XCTAssertEqual(purchase.mcc, "5411")
        XCTAssertEqual(purchase.category, "Продукты")
        XCTAssertEqual(BankDraft.amount(in: message), 850)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Minsk"))
        let expected = try XCTUnwrap(calendar.date(from: DateComponents(
            year: 2025, month: 5, day: 1, hour: 9, minute: 30, second: 0
        )))
        XCTAssertEqual(purchase.date, expected)
    }

    func testDollarPurchaseDoesNotImportRubleBalance() throws {
        let text = message.replacingOccurrences(of: "8.50 BYN", with: "8.50 USD")
            .replacingOccurrences(of: "TEST MARKET>MINSK>BY MCC:5411", with: "DEMO *GAME STORE>EXAMPLE>US MCC:5816")
        XCTAssertNil(BankDraft.amount(in: text))
        let purchase = try XCTUnwrap(BankDraft.purchase(in: text))
        XCTAssertEqual(purchase.currency, "USD")
        XCTAssertEqual(purchase.cents, 850)
    }

    func testMultilineCafePurchase() throws {
        let text = """
        OPLATA: 8.50 BYN
        KARTA #0000 DATA 01.05.2025 09:30:00
        TEST CAFE>MINSK>BY
        MCC:5812
        OSTATOK 900.00 BYN
        """
        let purchase = try XCTUnwrap(BankDraft.purchase(in: text))
        XCTAssertEqual(purchase.merchant, "TEST CAFE")
        XCTAssertEqual(purchase.mcc, "5812")
        XCTAssertEqual(purchase.category, "Кафе")
        XCTAssertEqual(purchase.cents, 850)
    }

    func testRejectsImpossibleCalendarDate() {
        let text = message.replacingOccurrences(of: "01.05.2025", with: "31.02.2025")
        XCTAssertNil(BankDraft.purchase(in: text))
        XCTAssertNil(BankDraft.amount(in: text))
    }

    func testBAL004RejectsFailureLabelsAcrossFormats() {
        for marker in ["FAILED", "CANCELLED", "DENIED", "Declined", "OTKAZ", "REVERSED", "REFUND"] {
            XCTAssertNil(BankDraft.amount(in: "Priorbank\n\(marker)\n10 BYN"))
            XCTAssertNil(BankDraft.purchase(in: message.replacingOccurrences(of: "TEST MARKET", with: marker.uppercased())))
        }
        XCTAssertEqual(BankDraft.amount(in: "Priorbank\nКофейня\n10 BYN"), 1000)
    }

    func testRejectsTwoMessages() {
        let text = message + "\n" + message
        XCTAssertNil(BankDraft.purchase(in: text))
        XCTAssertNil(BankDraft.amount(in: text))
    }
}
