import Foundation

/// Reads printf-style format specifiers (`%@`, `%lld`, `%1$@`, …) out of a string.
///
/// A translation must consume the same arguments, with the same types, as its
/// source. A dropped or retyped specifier shows the wrong value or none, and a
/// `%@` given an integer by `String(format:)` can crash at runtime.
public enum FormatSpecifiers {

    public enum Problem: Error, Equatable, Sendable {
        /// Positional (`%1$@`) and sequential (`%@`) specifiers in one string.
        case mixedPositionalAndSequential
        /// The same argument is read with two different conversions.
        case conflictingConversions(argument: Int)
    }

    /// Maps each argument slot to its conversion.
    public static func slots(in string: String) throws(Problem) -> [Int: String] {
        // %[n$][flags][width][.precision][length]conversion ; "%%" is a literal percent.
        // A regex literal is checked by the compiler, so there is no runtime failure path.
        let specifier = #/%(?:(\d+)\$)?[-+0#]*(?:\d+|\*)?(?:\.(?:\d+|\*))?(hh|h|ll|l|q|z|t|j|L)?([@dDiuUxXoOfFeEgGcCsSpaA%])/#
        var slots: [Int: String] = [:]
        var nextSequential = 1
        var sawPositional = false
        var sawSequential = false

        for match in string.matches(of: specifier) {
            let (_, position, length, conversionChar) = match.output
            if conversionChar == "%" { continue } // literal "%%"
            let conversion = String(length ?? "") + String(conversionChar)

            let argument: Int
            if let position, let explicit = Int(position) {
                sawPositional = true
                argument = explicit
            } else {
                sawSequential = true
                argument = nextSequential
                nextSequential += 1
            }
            if sawPositional && sawSequential { throw .mixedPositionalAndSequential }
            if let existing = slots[argument], existing != conversion {
                throw .conflictingConversions(argument: argument)
            }
            slots[argument] = conversion
        }
        return slots
    }

    /// `nil` when `translation` reads the same argument slots with the same conversions
    /// as `source`; otherwise a human-readable reason.
    public static func mismatch(source: String, translation: String) -> String? {
        let sourceSlots: [Int: String]
        do { sourceSlots = try slots(in: source) } catch { return "source: \(describe(error))" }
        let translatedSlots: [Int: String]
        do { translatedSlots = try slots(in: translation) } catch { return "translation: \(describe(error))" }
        guard sourceSlots != translatedSlots else { return nil }
        return "source reads \(render(sourceSlots)), translation reads \(render(translatedSlots))"
    }

    private static func describe(_ problem: Problem) -> String {
        switch problem {
        case .mixedPositionalAndSequential: "mixes positional and sequential specifiers"
        case .conflictingConversions(let argument): "argument \(argument) is read with two different types"
        }
    }

    private static func render(_ slots: [Int: String]) -> String {
        guard !slots.isEmpty else { return "no arguments" }
        return slots.keys.sorted().map { "#\($0) %\(slots[$0] ?? "?")" }.joined(separator: ", ")
    }
}
