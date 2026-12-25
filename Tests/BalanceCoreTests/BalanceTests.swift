import XCTest
import Foundation
@testable import BalanceCore

final class BalanceTests: XCTestCase {
    let a = UUID(), b = UUID()
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Minsk")!
        return c
    }
    func day(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2028, month: month, day: day))!
    }

    func testInputAndBalance() throws {
        let cost = try BYN.parse("80,50")
        XCTAssertEqual(try BYN.remaining(opening: 10000, expenses: [cost]), 1950)
        XCTAssertEqual(try BYN.parse("0,10") + BYN.parse("0.2"), 30)
        XCTAssertEqual(BYN.format(-3), "-0,03")
        XCTAssertEqual(BYN.format(.min), "-92233720368547758,08")
        for bad in ["", "-1", "1,", "1,,2", "1e3", "0.001", "92233720368547758.08"] {
            XCTAssertThrowsError(try BYN.parse(bad))
        }
        XCTAssertThrowsError(try BYN.remaining(opening: .min, expenses: [1]))
        XCTAssertThrowsError(try BYN.remaining(opening: 0, expenses: [0]))
    }

    func testRateAndBankersRounding() throws {
        XCTAssertEqual(try BYN.convert(250, rate: Decimal(35), scale: 1000), 875)
        XCTAssertEqual(try BYN.convert(250, rate: Decimal(35) / 10, scale: 100), 875)
        XCTAssertEqual(try BYN.convert(1005, rate: 1, scale: 1000), 100)
        XCTAssertEqual(try BYN.convert(1015, rate: 1, scale: 1000), 102)
        XCTAssertThrowsError(try BYN.convert(1, rate: 1, scale: 0))
    }

    func testTransferAndDuplicate() throws {
        var book = Ledger(opening: [a: 20000, b: 5000])
        let id = UUID()
        let transfer = Ledger.Action.transfer(to: b, amount: 4000, fee: 100)
        try book.record(transfer, id: id, account: a, date: day(1, 1))
        XCTAssertThrowsError(try book.record(transfer, id: id, account: a, date: day(1, 1)))
        XCTAssertEqual(book.balances, [a: 15900, b: 9000])
        let totals = try book.totals(in: day(1, 1)..<day(2, 1))
        XCTAssertEqual(totals.income, 0)
        XCTAssertEqual(totals.expense, 100)
    }

    func testFailedCreditIsAtomic() {
        let initial: [UUID: Int64] = [a: 10000, b: .max]
        var book = Ledger(opening: initial)
        XCTAssertThrowsError(try book.record(.transfer(to: b, amount: 1, fee: 0),
                                             id: UUID(), account: a, date: day(1, 1)))
        XCTAssertEqual(book.balances, initial)
    }

    func testRefundAtPeriodBoundary() throws {
        var book = Ledger(opening: [a: 10000])
        let id = UUID()
        try book.record(.expense(8000), id: id, account: a, date: day(1, 31))
        try book.record(.refund(original: id, amount: 3000), id: UUID(), account: a, date: day(2, 1))
        XCTAssertThrowsError(try book.record(.refund(original: id, amount: 5100),
                                              id: UUID(), account: a, date: day(2, 2)))
        XCTAssertEqual(try book.totals(in: day(1, 1)..<day(2, 1)).expense, 8000)
        XCTAssertEqual(try book.totals(in: day(2, 1)..<day(3, 1)).expense, -3000)
        XCTAssertEqual(try book.totals(in: day(1, 1)..<day(3, 1)).expense, 5000)
        XCTAssertEqual(book.balances[a], 5000)
    }

    func testDailyPlan() throws {
        for (balance, unpaid): (Int64, Int64) in [(50000, 7000), (43000, 0)] {
            let plan = try Budget.plan(balance: balance, reserved: 10000, unpaid: unpaid,
                today: day(5, 10), nextPayday: day(5, 15), calendar: calendar)
            XCTAssertEqual(plan.daily, 6600)
        }
        let third = try Budget.plan(balance: 10000, reserved: 0, unpaid: 0,
            today: day(5, 12), nextPayday: day(5, 15), calendar: calendar)
        XCTAssertEqual(third.daily, 3333)
        XCTAssertEqual(third.remainder, 1)
        let short = try Budget.plan(balance: 4500, reserved: 0, unpaid: 6000,
            today: day(5, 12), nextPayday: day(5, 15), calendar: calendar)
        XCTAssertEqual(short.daily, 0)
        XCTAssertEqual(short.deficit, 1500)
        XCTAssertThrowsError(try Budget.plan(balance: 0, reserved: 0, unpaid: 0,
            today: day(5, 15), nextPayday: day(5, 15), calendar: calendar))
    }

    func testLeapYear() throws {
        XCTAssertEqual(try Budget.period(at: day(2, 28), payday: 31, calendar: calendar),
                       day(1, 31)..<day(2, 29))
        XCTAssertEqual(try Budget.period(at: day(2, 29), payday: 31, calendar: calendar),
                       day(2, 29)..<day(3, 31))
    }

    func testBAL002MonthlyExpenseBeyondInt64() throws {
        let expenses: [Int64] = [.max, 1]
        XCTAssertEqual(try BYN.remaining(opening: 0, expenses: expenses), Int64.min)
        XCTAssertEqual(BYN.reportLabel(expenses.reduce(Decimal.zero) { $0 + Decimal($1) }),
                       "92233720368547758,08 BYN")
        XCTAssertEqual(BYN.reportLabel(8050), "80,50 BYN")
        XCTAssertEqual(BYN.reportLabel(1), "0,01 BYN")
    }

    func testBAL003MinskMidnightWhileUTCDateUnchanged() throws {
        let midnight = day(5, 14)
        let before = midnight.addingTimeInterval(-1)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        XCTAssertTrue(utc.isDate(before, inSameDayAs: midnight))
        func daily(_ now: Date) throws -> Int64 {
            let period = try Budget.period(at: now, payday: 15, calendar: calendar)
            return try Budget.plan(balance: 10000, reserved: 0, unpaid: 0, today: now,
                nextPayday: period.upperBound, calendar: calendar).daily
        }
        XCTAssertEqual(try daily(before), 5000)
        XCTAssertEqual(try daily(midnight), 10000)
    }
}
