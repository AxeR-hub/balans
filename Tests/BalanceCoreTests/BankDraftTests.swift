import XCTest
@testable import BalanceCore

final class BankDraftTests: XCTestCase {
    func testPurchaseIsNotBalance() {
        for input in ["Покупка 80,50 BYN", "Оплата: 80.50 BYN. Остаток 123 BYN",
                      "Purchase 80.50 BYN", "покупка 80,5 BYN; Остаток: 0 BYN"] {
            XCTAssertEqual(BankDraft.amount(in: input), 8050)
        }
    }

    func testThreeLineAndWallet() {
        XCTAssertEqual(BankDraft.amount(in: "Priorbank\nМагазин\n31.21 Br"), 3121)
        XCTAssertEqual(BankDraft.amount(in: "Приорбанк\r\nКафе\r\n31,21 BYN"), 3121)
        XCTAssertEqual(BankDraft.labeledAmount("31,21 Br"), 3121)
        for value in ["31.21", "31.21 USD", "0 Br", "−1 Br", "31.215 BYN", "1 2 Br"] {
            XCTAssertNil(BankDraft.labeledAmount(value))
        }
        for item in ["Код 1111", "Отказ", "Возврат", "Остаток", "Перевод", "Кафе 10 USD"] {
            XCTAssertNil(BankDraft.amount(in: "Priorbank\n\(item)\n31.21 Br"))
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
