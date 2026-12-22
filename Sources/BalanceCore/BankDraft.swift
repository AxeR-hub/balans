import Foundation

public enum BankDraft {
    /// Accept only a complete purchase message. Never scan for the first number.
    public static func amount(in text: String) -> Int64? {
        guard text.utf8.count <= 512 else { return nil }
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
                  !denied.contains(where: { merchant.contains($0) }) else { return nil }
            return labeledAmount(lines[2])
        }
        let number = #"[0-9]{1,17}(?:[.,][0-9]{1,2})?"#
        let pattern = #"(?i)\A\s*(?:покупка|оплата|purchase)(?::\s*|\s+)("#
            + number + #")\s+BYN(?:[.;,]?\s+остаток(?::\s*|\s+)("#
            + number + #")\s+BYN)?\.?\s*\z"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let purchase = Range(match.range(at: 1), in: text),
              let cents = try? BYN.parse(String(text[purchase])), cents > 0 else {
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
}
