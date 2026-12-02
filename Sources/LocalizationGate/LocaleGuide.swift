import Foundation

/// What a team decides once per locale and then hands to every translator,
/// human or model: the register, the audience, the glossary, and the words
/// that must never be translated. It is the machine-checkable half of a
/// `TRANSLATION.md`.
public struct LocaleGuide: Sendable, Equatable {
    public let locale: String
    /// e.g. "Everyday spoken Hindi with the polite आप form used in shopping apps; avoid Sanskrit-heavy vocabulary."
    public let register: String
    public let audience: String
    public let glossary: [GlossaryRule]
    /// Brand and product names that must appear verbatim whenever the source contains them.
    public let doNotTranslate: [String]

    public init(
        locale: String,
        register: String,
        audience: String,
        glossary: [GlossaryRule] = [],
        doNotTranslate: [String] = []
    ) {
        self.locale = locale
        self.register = register
        self.audience = audience
        self.glossary = glossary
        self.doNotTranslate = doNotTranslate
    }

    /// Every way `translation` breaks this guide, for the given `source` text.
    /// Matching is case-insensitive and by substring, so it is a tripwire for
    /// known-bad terms, not a grammar check.
    public func violations(source: String, translation: String) -> [String] {
        var problems: [String] = []
        for rule in glossary where source.containsIgnoringCase(rule.sourceTerm) {
            if !translation.containsIgnoringCase(rule.required) {
                problems.append("\"\(rule.sourceTerm)\" must be translated as \"\(rule.required)\"")
            }
            for banned in rule.forbidden where translation.containsIgnoringCase(banned) {
                problems.append("\"\(banned)\" is a banned rendering of \"\(rule.sourceTerm)\"")
            }
        }
        for name in doNotTranslate where source.contains(name) && !translation.contains(name) {
            problems.append("\"\(name)\" must stay untranslated")
        }
        return problems
    }
}

extension String {
    /// Case-insensitive substring match that doesn't depend on the build machine's
    /// locale (on a Turkish-locale Mac, "I" would otherwise lowercase to dotless "ı").
    func containsIgnoringCase(_ other: String, locale: Locale = Locale(identifier: "en_US_POSIX")) -> Bool {
        range(of: other, options: .caseInsensitive, locale: locale) != nil
    }
}

/// One glossary decision: whenever the source says `sourceTerm`, the translation
/// says `required` and none of `forbidden`.
public struct GlossaryRule: Sendable, Equatable {
    public let sourceTerm: String
    public let required: String
    public let forbidden: [String]

    public init(sourceTerm: String, required: String, forbidden: [String] = []) {
        self.sourceTerm = sourceTerm
        self.required = required
        self.forbidden = forbidden
    }
}
