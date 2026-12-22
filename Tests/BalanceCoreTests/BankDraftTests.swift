import XCTest
@testable import BalanceCore

final class BankDraftTests: XCTestCase {
    func testPurchaseIsNotBalance() {
        for input in ["Покупка 80,50 BYN", "Оплата: 80.50 BYN. Остаток 123 BYN",
                      "Purchase 80.50 BYN", "покупка 80,5 BYN; Остаток: 0 BYN"] {
            XCTAssertEqual(BankDraft.amount(in: input), 8050)
        }
    }

    func testUnsafeOrAmbiguousMessages() {
        for input in ["Код 1234 Покупка 80 BYN", "Оплата 80 BYN отклонена", "Возврат 80 BYN",
                      "Перевод 80 BYN", "Доход 80 BYN", "Покупка 80 USD", "Покупка 80 BYN Оплата 20 BYN",
                      "Оплата 1,2.3 BYN", "Оплата 0 BYN", "Оплата -1 BYN", "Остаток 80 BYN",
                      "Покупка 92233720368547758,08 BYN", "Покупка 1 BYN. Код 1111",
                      "Покупка 1 BYN" + String(repeating: " ", count: 512)] {
            XCTAssertNil(BankDraft.amount(in: input))
        }
    }
}
