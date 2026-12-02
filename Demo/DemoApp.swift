import SwiftUI
import LocalizationGate
import LocalizationGateFixtures

@main
struct DemoApp: App {
    var body: some Scene {
        WindowGroup {
            RootView(initial: Screen(launchArguments: ProcessInfo.processInfo.arguments))
        }
    }
}

enum Screen: String, CaseIterable, Identifiable {
    case gate = "Ship gate"
    case prompt = "Prompt & variants"
    var id: String { rawValue }

    /// `-screen prompt` opens the second screen; anything else opens the gate.
    init(launchArguments: [String]) {
        if let flag = launchArguments.firstIndex(of: "-screen"),
           launchArguments.indices.contains(flag + 1),
           launchArguments[flag + 1] == "prompt" {
            self = .prompt
        } else {
            self = .gate
        }
    }
}

struct RootView: View {
    @State private var screen: Screen

    init(initial: Screen) {
        _screen = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Screen", selection: $screen) {
                    ForEach(Screen.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)

                switch screen {
                case .gate: GateView()
                case .prompt: PromptView()
                }
            }
            .navigationTitle("LocalizationGate")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Ship gate

struct GateView: View {
    private let result: Result<[Finding], Error> = Result {
        Fixtures.gate.evaluate(try Fixtures.catalog(), ledger: try Fixtures.ledger())
    }

    var body: some View {
        switch result {
        case .failure(let error):
            ContentUnavailableView("Fixture failed to load", systemImage: "xmark.octagon",
                                   description: Text(String(describing: error)))
        case .success(let findings):
            List {
                Section {
                    summary(findings)
                }
                ForEach(groups(findings), id: \.title) { group in
                    Section(group.title) {
                        if group.findings.isEmpty {
                            Label("No findings in this locale", systemImage: "checkmark.seal.fill")
                                .foregroundStyle(.green)
                        }
                        ForEach(group.findings) { FindingRow(finding: $0) }
                    }
                }
            }
        }
    }

    private func summary(_ findings: [Finding]) -> some View {
        let blocking = findings.filter(\.blocks).count
        func count(_ locale: String?) -> Int { findings.filter { $0.blocks && $0.locale == locale }.count }
        let warnings = findings.count - blocking
        return VStack(alignment: .leading, spacing: 6) {
            Label(blocking == 0 ? "Ready to ship" : "Blocked: \(blocking) issues",
                  systemImage: blocking == 0 ? "checkmark.circle.fill" : "hand.raised.fill")
                .font(.headline)
                .foregroundStyle(blocking == 0 ? .green : .red)
            Text("Hindi \(count("hi")) · German \(count("de")) · key-level \(count(nil)) · \(warnings) warning\(warnings == 1 ? "" : "s")")
                .font(.subheadline.monospacedDigit())
            Text("Fixture catalog for a fictional app")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private struct Group {
        let title: String
        let findings: [Finding]
    }

    private func groups(_ findings: [Finding]) -> [Group] {
        [
            Group(title: "Hindi (hi)", findings: findings.filter { $0.locale == "hi" }),
            Group(title: "German (de)", findings: findings.filter { $0.locale == "de" }),
            Group(title: "Key-level (every locale)", findings: findings.filter { $0.locale == nil }),
            Group(title: "Other", findings: findings.filter { ![nil, "hi", "de"].contains($0.locale) })
        ].filter { $0.title != "Other" || !$0.findings.isEmpty }
    }
}

struct FindingRow: View {
    let finding: Finding

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: finding.blocks ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(finding.blocks ? .red : .orange)
                .accessibilityLabel(finding.blocks ? "Blocking" : "Warning")
            VStack(alignment: .leading, spacing: 2) {
                Text(finding.key).font(.subheadline.monospaced().weight(.semibold))
                Text(finding.kind.rawValue).font(.caption.monospaced()).foregroundStyle(.secondary)
                Text(finding.detail).font(.callout)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Prompt and variants

struct PromptView: View {
    private let key = "cart.checkout"

    private var prompt: String {
        do {
            return try TranslationPrompt.make(key: key, in: Fixtures.catalog(), guide: Fixtures.hindiGuide)
        } catch {
            return "Could not build prompt: \(error)"
        }
    }

    private var variants: Result<[CheckedVariant], Error> {
        Result {
            guard let source = try Fixtures.catalog().sourceText(for: key) else {
                throw TranslationPrompt.BuildError.sourceUsesVariations(key: key)
            }
            return try VariantReview.check(reply: Data(Fixtures.checkoutReplyJSON.utf8),
                                           source: source, guide: Fixtures.hindiGuide)
        }
    }

    var body: some View {
        List {
            Section {
                switch variants {
                case .failure(let error):
                    Text("Reply rejected: \(String(describing: error))").foregroundStyle(.red)
                case .success(let checked):
                    ForEach(checked) { VariantRow(checked: $0) }
                }
            } header: {
                Text("Canned model reply for cart.checkout → hi, checked")
            } footer: {
                Text("A clean variant is a candidate for a native speaker, not a translation to ship.")
            }
            Section("The prompt that produced it") {
                Text(prompt)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
        }
    }
}

struct VariantRow: View {
    let checked: CheckedVariant

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(checked.variant.register).font(.caption.weight(.bold)).textCase(.uppercase)
                Spacer()
                Label(checked.isCandidate ? "Candidate" : "Rejected",
                      systemImage: checked.isCandidate ? "person.fill.checkmark" : "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(checked.isCandidate ? .green : .red)
            }
            Text(checked.variant.text).font(.body)
            Text("Back: \(checked.variant.backTranslation)").font(.caption).foregroundStyle(.secondary)
            ForEach(checked.problems, id: \.self) { problem in
                Text("• \(problem)").font(.caption).foregroundStyle(.red)
            }
        }
        .padding(.vertical, 2)
    }
}
