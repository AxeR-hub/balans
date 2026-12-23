import Foundation

public enum BankDraft {
    private static func rejected(_ value: String) -> Bool {
        let text = value.uppercased()
        let blocked = ["OTP", "CODE", "KOD", "DECLIN", "DENIED", "FAILED", "REFUND",
                       "REVERSE", "CANCEL", "OTKAZ", "OTKLON", "VOZVRAT", "OTMEN",
                       "PEREVOD", "TRANSFER", "OPLATA", "OSTATOK", "BALANCE", "PASSWORD"]
        return blocked.contains { text.contains($0) }
    }

    /// Accept only a complete purchase message. Never scan for the first number.
    public static func amount(in text: String) -> Int64? {
        guard text.utf8.count <= 512 else { return nil }
        if let item = purchase(in: text) {
            return item.currency == "BYN" ? item.cents : nil
        }
        let lines = text.split(omittingEmptySubsequences: false, whereSeparator: { $0.isNewline })
            .map { $0.trimmingCharacters(in: .whitespaces) }
        if lines.count == 3 {
            let headers = ["priorbank", "приорбанк", "оплата", "покупка", "priorbank • оплата"]
            let merchant = lines[1].lowercased()
            let denied = ["код", "otp", "парол", "отказ", "отклон", "возврат", "отмен",
                          "перевод", "остаток", "баланс", "refund", "declined", "code", "balance",
                          "зачисл", "пополн", "доход", "byn", "usd", "eur", "rub", "http"]
            guard headers.contains(lines[0].lowercased()), !merchant.isEmpty,
                  merchant.count <= 80, merchant.contains(where: { $0.isLetter }),
                  !merchant.contains(where: { $0.isNumber }),
                  !rejected(merchant),
                  !denied.contains(where: { merchant.contains($0) }) else { return nil }
            return labeledAmount(lines[2])
        }
        let number = #"[0-9]{1,17}(?:[.,][0-9]{1,2})?"#
        let pattern = #"(?i)\A\s*(?:покупка|оплата|purchase)(?::\s*|\s+)("#
            + number + #")\s+BYN(?:[.;,]?\s+остаток(?::\s*|\s+)("#
            + number + #")\s+BYN)?\.?\s*\z"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let priceRange = Range(match.range(at: 1), in: text),
              let cents = try? BYN.parse(String(text[priceRange])), cents > 0 else {
            return nil
        }
        if let balance = Range(match.range(at: 2), in: text) {
            let raw = String(text[balance])
            if raw.contains(where: { $0 >= "1" && $0 <= "9" }),
               (try? BYN.parse(raw)) == nil {
                return nil
            }
        }
        return cents
    }

    /// Accept a currency-labelled Shortcuts field, never an arbitrary number.
    public static func labeledAmount(_ input: String) -> Int64? {
        guard input.utf8.count <= 64 else { return nil }
        let fields = input.split(whereSeparator: { $0.isWhitespace })
        guard fields.count == 2, ["byn", "br"].contains(fields[1].lowercased()),
              let cents = try? BYN.parse(String(fields[0])), cents > 0 else { return nil }
        return cents
    }

    public struct Purchase: Equatable, Sendable, Codable {
        public let cents: Int64
        public let currency: String
        public let merchant: String
        public let date: Date
        public let mcc: String
        public let category: String
    }

    /// Synthetic template only. Card suffix and balance are never returned.
    public static func purchase(in text: String) -> Purchase? {
        guard text.utf8.count <= 512 else { return nil }
        let line = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        let pattern = #"\AOPLATA: ([0-9]{1,17}\.[0-9]{2}) (BYN|USD) KARTA #[0-9]{4} DATA "#
            + #"([0-9]{2}\.[0-9]{2}\.[0-9]{4} [0-9]{2}:[0-9]{2}:[0-9]{2}) "#
            + #"([A-Z][A-Z .*&'-]{0,79})>([A-Z][A-Z -]{0,39})>[A-Z]{2} "#
            + #"MCC:([0-9]{4}) OSTATOK ([0-9]{1,17}\.[0-9]{2}) BYN\z"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line))
        else { return nil }
        func field(_ index: Int) -> String {
            (line as NSString).substring(with: match.range(at: index))
        }
        let merchant = field(4)
        let location = merchant + " " + field(5)
        guard !rejected(location),
              !merchant.hasSuffix(" "), !field(5).hasSuffix(" "),
              let cents = try? BYN.parse(field(1)), cents > 0,
              field(7) == "0.00" || (try? BYN.parse(field(7))) != nil,
              let zone = TimeZone(identifier: "Europe/Minsk") else { return nil }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = zone
        formatter.dateFormat = "dd.MM.yyyy HH:mm:ss"
        formatter.isLenient = false
        guard let date = formatter.date(from: field(3)),
              formatter.string(from: date) == field(3) else { return nil }

        let mcc = field(6)
        let category = ["5411": "Продукты", "5812": "Кафе"][mcc] ?? "Прочее"
        return Purchase(cents: cents, currency: field(2), merchant: merchant,
                        date: date, mcc: mcc, category: category)
    }
}
