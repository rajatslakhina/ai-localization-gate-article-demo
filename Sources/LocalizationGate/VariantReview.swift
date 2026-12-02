import Foundation

/// One candidate translation returned by the model. Missing fields decode as
/// empty strings, so one bad variant is flagged instead of sinking the reply.
public struct Variant: Decodable, Sendable, Equatable {
    public let register: String
    public let text: String
    public let backTranslation: String

    public init(register: String, text: String, backTranslation: String) {
        self.register = register
        self.text = text
        self.backTranslation = backTranslation
    }

    private enum CodingKeys: String, CodingKey { case register, text, backTranslation }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        register = try c.decodeIfPresent(String.self, forKey: .register) ?? ""
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        backTranslation = try c.decodeIfPresent(String.self, forKey: .backTranslation) ?? ""
    }
}

/// A variant plus every mechanical problem found in it. A variant with no
/// problems is a candidate for a native speaker, not a translation to ship.
public struct CheckedVariant: Sendable, Equatable, Identifiable {
    public let index: Int
    public let variant: Variant
    public let problems: [String]
    public var id: Int { index }
    public var isCandidate: Bool { problems.isEmpty }
}

/// Parses and checks a model's reply to a `TranslationPrompt`.
public enum VariantReview {

    public enum ParseError: Error, Equatable, Sendable {
        /// The reply is not JSON at all.
        case notJSON
        /// The reply is JSON but has no `variants` array of objects.
        case wrongShape
        case wrongVariantCount(Int)
    }

    private struct Reply: Decodable { let variants: [Variant] }

    /// Throws when the reply is unusable as a whole; otherwise returns every
    /// variant with its problems, so a reviewer sees why a variant was dropped.
    /// A reply wrapped in a Markdown code fence is accepted.
    public static func check(
        reply: Data,
        source: String,
        guide: LocaleGuide
    ) throws(ParseError) -> [CheckedVariant] {
        let body = unfenced(reply)
        guard (try? JSONSerialization.jsonObject(with: body, options: .fragmentsAllowed)) != nil else { throw .notJSON }
        let parsed: Reply
        do { parsed = try JSONDecoder().decode(Reply.self, from: body) } catch { throw .wrongShape }
        guard (2...3).contains(parsed.variants.count) else { throw .wrongVariantCount(parsed.variants.count) }

        return parsed.variants.enumerated().map { index, variant in
            var problems: [String] = []
            if variant.register.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                problems.append("no register tag")
            }
            if variant.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                problems.append("empty text")
            }
            if variant.backTranslation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                problems.append("no back-translation, so a non-speaker can't check the meaning")
            }
            if let reason = FormatSpecifiers.mismatch(source: source, translation: variant.text) {
                problems.append("format specifiers: \(reason)")
            }
            problems += guide.violations(source: source, translation: variant.text)
            return CheckedVariant(index: index, variant: variant, problems: problems)
        }
    }

    /// Strips a leading ```json / ``` fence and its closing fence, if present.
    static func unfenced(_ data: Data) -> Data {
        guard let text = String(data: data, encoding: .utf8) else { return data }
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("```") else { return data }
        if let firstNewline = trimmed.firstIndex(of: "\n") {
            trimmed = String(trimmed[trimmed.index(after: firstNewline)...])
        } else {
            return data
        }
        if trimmed.hasSuffix("```") {
            trimmed = String(trimmed.dropLast(3))
        }
        return Data(trimmed.utf8)
    }
}
