import Foundation

/// Finds a one-time code (OTP) in a notification so the Mac can offer to copy it.
/// Only text that talks about a code counts; the number nearest that wording wins.
enum OneTimeCode {
    private static let keywords = try! NSRegularExpression(
        pattern: #"\b(code|otp|passcode|password|pin|verification|verify|one[- ]time|2fa|two[- ]factor|login|log in|sign[- ]in|security|authentication|authorise|authorize|token)\b"#,
        options: [.caseInsensitive])
    /// 4–8 digits, or 3+3 digits split by a space or dash ("123 456", "123-456").
    private static let digits = try! NSRegularExpression(pattern: #"(?<![\d.,$€£₹])(\d{3}[ -]\d{3}|\d{4,8})(?![\d.,]\d)"#)
    /// Upper-case letters and digits mixed, 6–8 long ("K7Q2XM").
    private static let mixed = try! NSRegularExpression(pattern: #"\b(?=[A-Z0-9]*\d)(?=[A-Z0-9]*[A-Z])[A-Z0-9]{6,8}\b"#)

    static func find(in text: String) -> String? {
        let ns = text as NSString
        let all = NSRange(location: 0, length: ns.length)
        let hints = keywords.matches(in: text, range: all).map(\.range)
        guard !hints.isEmpty else { return nil }

        func nearest(_ regex: NSRegularExpression, accept: (String, NSRange) -> Bool) -> String? {
            regex.matches(in: text, range: all)
                .map { ($0.range(at: regex.numberOfCaptureGroups > 0 ? 1 : 0)) }
                .filter { accept(ns.substring(with: $0), $0) }
                .min { distance($0, hints) < distance($1, hints) }
                .map { ns.substring(with: $0).replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "-", with: "") }
        }
        if let code = nearest(digits, accept: { s, range in
            // Skip years and amounts ("in 2025", "Rs 1500", "1500 USD").
            if s.count == 4, let y = Int(s), (1990...2100).contains(y) { return false }
            let before = ns.substring(with: NSRange(location: max(0, range.location - 4), length: min(4, range.location))).lowercased()
            let after = ns.substring(with: NSRange(location: range.location + range.length,
                                                   length: min(4, ns.length - range.location - range.length))).lowercased()
            return !before.contains("rs") && !before.contains("inr") && !after.hasPrefix(" usd") && !after.hasPrefix(" inr")
                && !after.hasPrefix("%")
        }) { return code }
        return nearest(mixed, accept: { _, _ in true })
    }

    private static func distance(_ r: NSRange, _ hints: [NSRange]) -> Int {
        hints.map { h in
            if NSIntersectionRange(r, h).length > 0 { return 0 }
            return r.location >= h.location + h.length ? r.location - (h.location + h.length) : h.location - (r.location + r.length)
        }.min() ?? .max
    }
}
