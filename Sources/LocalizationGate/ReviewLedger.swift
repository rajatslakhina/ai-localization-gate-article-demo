import Foundation

/// A record that a named native speaker approved one exact translation of one
/// exact source string.
///
/// The catalog's `state` field is not proof of review: any tool that can edit
/// the file, including a coding agent, can write `"translated"`. A ledger
/// record binds the approval to both texts, so if either the translation or
/// the source changes after review, the approval no longer counts.
public struct ReviewRecord: Codable, Sendable, Equatable {
    public let key: String
    public let locale: String
    /// The source-language text the reviewer translated from.
    public let sourceValue: String
    /// The exact translation the reviewer approved.
    public let reviewedValue: String
    public let reviewer: String
    /// ISO 8601 date, kept as text so the ledger stays diff-friendly. Informational only.
    public let date: String

    public init(key: String, locale: String, sourceValue: String, reviewedValue: String, reviewer: String, date: String) {
        self.key = key
        self.locale = locale
        self.sourceValue = sourceValue
        self.reviewedValue = reviewedValue
        self.reviewer = reviewer
        self.date = date
    }
}

/// The team's review records, checked into the repo next to the catalog.
///
/// The ledger is a file, so anything that can edit the repo can edit it.
/// Protect it with CODEOWNERS and required reviews from your native speakers.
public struct ReviewLedger: Codable, Sendable, Equatable {
    public private(set) var records: [ReviewRecord]

    public init(records: [ReviewRecord] = []) {
        self.records = records
    }

    public static func decode(_ data: Data) throws -> ReviewLedger {
        try JSONDecoder().decode(ReviewLedger.self, from: data)
    }

    /// Pretty-printed, key-sorted JSON, so approvals show up as small diffs.
    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    /// The record for `key` in `locale` that appears last in `records`, if any.
    /// Order in the file decides, not `date`: append new approvals at the end.
    public func record(key: String, locale: String) -> ReviewRecord? {
        records.last { $0.key == key && $0.locale == locale }
    }

    /// Appends an approval. Call it from the tool your reviewers use to accept a variant.
    public mutating func approve(key: String, locale: String, source: String, value: String,
                                 reviewer: String, date: String) {
        records.append(ReviewRecord(key: key, locale: locale, sourceValue: source, reviewedValue: value,
                                    reviewer: reviewer, date: date))
    }
}
