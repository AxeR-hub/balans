import XCTest
import Foundation
@testable import BalanceCore

final class RefundBoundaryTests: XCTestCase {
    func testBAL001RefundDoesNotCauseIntermediateOverflow() throws {
        let time = Date(timeIntervalSince1970: 1)
        let period = time..<time.addingTimeInterval(1)
        // Different keys exercise different dictionary enumeration orders.
        for _ in 0..<128 {
            let account = UUID(), purchase = UUID()
            var book = Ledger(opening: [account: .max])
            try book.record(.expense(.max), id: purchase, account: account, date: time)
            try book.record(.refund(original: purchase, amount: 1), id: UUID(), account: account, date: time)
            try book.record(.expense(1), id: UUID(), account: account, date: time)
            XCTAssertEqual(book.balances[account], 0)
            let totals = try book.totals(in: period)
            XCTAssertEqual(totals.expense, Int64.max)
        }
    }

    func testBAL001TrueOverflowStillThrows() throws {
        let time = Date(timeIntervalSince1970: 1)
        let account = UUID()
        var book = Ledger(opening: [account: .max])
        try book.record(.expense(.max), id: UUID(), account: account, date: time)
        try book.record(.expense(1), id: UUID(), account: account, date: time)
        XCTAssertThrowsError(try book.totals(in: time..<time.addingTimeInterval(1))) {
            XCTAssertEqual($0 as? FinanceError, .overflow)
        }
    }
}
