import Foundation

/// A BYN-only journal. All amounts are minor units. Dates are absolute instants.
public struct Ledger {
    public enum Action {
        case income(Int64)
        case expense(Int64)
        case transfer(to: UUID, amount: Int64, fee: Int64)
        case refund(original: UUID, amount: Int64)
    }

    private struct Purchase {
        let account: UUID
        let date: Date
        var refundable: Int64
    }

    public private(set) var balances: [UUID: Int64]
    private var purchases: [UUID: Purchase] = [:]
    private var events: [UUID: (date: Date, income: Int64, expense: Int64)] = [:]

    public init(opening: [UUID: Int64]) { balances = opening }

    public mutating func record(_ action: Action, id: UUID, account: UUID, date: Date) throws {
        guard events[id] == nil else { throw FinanceError.duplicate }
        guard let balance = balances[account] else { throw FinanceError.unknownAccount }
        var income: Int64 = 0
        var expense: Int64 = 0
        switch action {
        case let .income(value):
            guard value > 0 else { throw FinanceError.invalidAmount }
            balances[account] = try addCents(balance, value)
            income = value
        case let .expense(value):
            guard value > 0 else { throw FinanceError.invalidAmount }
            balances[account] = try addCents(balance, -value)
            purchases[id] = Purchase(account: account, date: date, refundable: value)
            expense = value
        case let .transfer(to, amount, fee):
            guard let target = balances[to] else { throw FinanceError.unknownAccount }
            guard account != to, amount > 0, fee >= 0 else { throw FinanceError.invalidAmount }
            // Validate both legs before touching either account.
            let debit = try addCents(addCents(balance, -amount), -fee)
            let credit = try addCents(target, amount)
            balances[account] = debit
            balances[to] = credit
            expense = fee
        case let .refund(original, amount):
            guard var purchase = purchases[original], account == purchase.account,
                  date >= purchase.date, amount > 0, amount <= purchase.refundable else {
                throw FinanceError.invalidRefund
            }
            balances[account] = try addCents(balance, amount)
            purchase.refundable -= amount
            purchases[original] = purchase
            expense = -amount
        }
        events[id] = (date, income, expense)
    }

    public func totals(in period: Range<Date>) throws -> (income: Int64, expense: Int64) {
        var income: Int64 = 0
        var expense = Decimal.zero
        for event in events.values where period.contains(event.date) {
            income = try addCents(income, event.income)
            expense += Decimal(event.expense)
        }
        // Refunds can cancel debits after an intermediate sum exceeds Int64.
        guard let net = Int64(NSDecimalNumber(decimal: expense).stringValue) else {
            throw FinanceError.overflow
        }
        return (income, net)
    }
}
