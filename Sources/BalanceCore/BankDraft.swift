import Foundation

public enum BankDraft {
    /// Accept only a complete purchase message. Never scan for the first number.
    public static func amount(in text: String) -> Int64? {
        guard text.utf8.count <= 512 else { return nil }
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
}
