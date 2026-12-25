import Foundation

public enum FinanceError: Error, Equatable {
    case invalidAmount, overflow, unknownAccount, duplicate, invalidRefund, invalidDate
}

func addCents(_ a: Int64, _ b: Int64) throws -> Int64 {
    let (result, overflow) = a.addingReportingOverflow(b)
    guard !overflow else { throw FinanceError.overflow }
    return result
}

public enum BYN {
    /// Decimal is an integral number of kopecks, even for totals above Int64.
    static func reportLabel(_ cents: Decimal) -> String {
        let raw = NSDecimalNumber(decimal: abs(cents)).stringValue
        let digits = String(repeating: "0", count: max(0, 3 - raw.count)) + raw
        let sign = cents < 0 ? "-" : ""
        return sign + String(digits.dropLast(2)) + "," + String(digits.suffix(2)) + " BYN"
    }

    /// Manual amounts must already fit the minor unit. No silent rounding.
    public static func parse(_ text: String) throws -> Int64 {
        let parts = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
            .split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count),
              parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }),
              parts.count == 1 || parts[1].count <= 2 else { throw FinanceError.invalidAmount }
        let fraction = parts.count == 2 ? String(parts[1]) : ""
        let digits = String(parts[0]) + fraction + String(repeating: "0", count: 2 - fraction.count)
        guard let cents = Int64(digits) else { throw FinanceError.overflow }
        return cents
    }

    public static func format(_ cents: Int64) -> String {
        let value = cents.magnitude
        let fraction = value % 100
        return (cents < 0 ? "-" : "") + String(value / 100) + ","
            + (fraction < 10 ? "0" : "") + String(fraction)
    }

    public static func remaining(opening: Int64, expenses: [Int64]) throws -> Int64 {
        try expenses.reduce(opening) { balance, cost in
            guard cost > 0 else { throw FinanceError.invalidAmount }
            return try addCents(balance, -cost)
        }
    }

    /// Input in major foreign units. The official rate covers 'scale' units.
    public static func convert(_ amount: Decimal, rate: Decimal, scale: Int) throws -> Int64 {
        guard amount >= 0, rate > 0, scale > 0 else { throw FinanceError.invalidAmount }
        var a = amount, r = rate, divisor = Decimal(scale), hundred = Decimal(100)
        var product = Decimal(), scaled = Decimal(), raw = Decimal(), rounded = Decimal()
        guard NSDecimalMultiply(&product, &a, &r, .bankers) == .noError,
              NSDecimalMultiply(&scaled, &product, &hundred, .bankers) == .noError,
              NSDecimalDivide(&raw, &scaled, &divisor, .bankers) == .noError else {
            throw FinanceError.overflow
        }
        NSDecimalRound(&rounded, &raw, 0, .bankers)
        guard let cents = Int64(NSDecimalNumber(decimal: rounded).stringValue) else {
            throw FinanceError.overflow
        }
        return cents
    }
}
