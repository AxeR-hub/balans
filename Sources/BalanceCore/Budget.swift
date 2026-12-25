import Foundation

public enum Budget {
    public static func period(at date: Date, payday: Int, calendar: Calendar) throws -> Range<Date> {
        guard (1...31).contains(payday),
              let first = calendar.dateInterval(of: .month, for: date)?.start else {
            throw FinanceError.invalidDate
        }
        func boundary(_ offset: Int) throws -> Date {
            guard let month = calendar.date(byAdding: .month, value: offset, to: first),
                  let days = calendar.range(of: .day, in: .month, for: month),
                  let day = calendar.date(byAdding: .day, value: min(payday, days.count) - 1, to: month)
            else { throw FinanceError.invalidDate }
            return day
        }
        let current = try boundary(0)
        if date < current { return try boundary(-1)..<current }
        return current..<(try boundary(1))
    }

    public static func plan(balance: Int64, reserved: Int64, unpaid: Int64,
                            today: Date, nextPayday: Date, calendar: Calendar) throws
        -> (daily: Int64, remainder: Int64, deficit: Int64) {
        guard reserved >= 0, unpaid >= 0 else { throw FinanceError.invalidAmount }
        guard let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: today),
            to: calendar.startOfDay(for: nextPayday)).day, days > 0 else {
            throw FinanceError.invalidDate
        }
        let free = try addCents(addCents(balance, -reserved), -unpaid)
        guard free != Int64.min else { throw FinanceError.overflow }
        if free < 0 { return (0, 0, -free) }
        return (free / Int64(days), free % Int64(days), 0)
    }
}
