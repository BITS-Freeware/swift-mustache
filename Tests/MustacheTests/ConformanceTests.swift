import XCTest
import Foundation
@testable import Mustache

/// Runs the vendored official Mustache spec cases (Tests/Conformance/spec).
///
/// Cases whose file/name is listed in `expectedPassing` are asserted; every
/// other case is listed as an expected failure (one line each) and not
/// asserted, so the suite stays green while the library is built up
/// milestone by milestone. `"*"` means every case in the file.
final class ConformanceTests: XCTestCase {
    /// Files in the vendored spec directory, in roadmap order.
    private static let specFiles = [
        "interpolation", "sections", "inverted", "comments", "delimiters",
        "partials", "~lambdas", "~inheritance", "~dynamic-names",
    ]

    /// Which cases are expected to pass right now. Empty: none (M0).
    /// M3: interpolation, sections, inverted, comments, delimiters.
    /// M4: partials. M5: ~lambdas, ~inheritance, ~dynamic-names.
    static let expectedPassing: [String: Set<String>] = [
        "interpolation": ["*"],
        "sections": ["*"],
        "inverted": ["*"],
        "comments": ["*"],
        "partials": ["*"],
        // All delimiters cases. The two that use partials were deferred to M4
        // and now pass.
        "delimiters": [
            "Pair Behavior", "Special Characters", "Sections", "Inverted Sections",
            "Surrounding Whitespace", "Outlying Whitespace (Inline)",
            "Standalone Tag", "Indented Standalone Tag", "Standalone Line Endings",
            "Standalone Without Previous Line", "Standalone Without Newline",
            "Pair with Padding", "Partial Inheritence", "Post-Partial Behavior",
        ],
        // M5: lambdas.
        "~lambdas": ["*"],
        "~inheritance": ["*"],
        "~dynamic-names": ["*"],
    ]

    /// Swift equivalents of the lambda cases, keyed by test name, then by
    /// the name the case's data uses for the lambda. Each closure mirrors the
    /// upstream `!code` value for that case.
    static let lambdas: [String: [String: (String) -> String]] = {
        // "Multiple Calls" needs to count invocations across calls.
        final class Counter {
            private var n = 0
            func next() -> Int { n += 1; return n }
        }
        let calls = Counter()
        return [
            "Interpolation": ["lambda": { _ in "world" }],
            "Interpolation - Expansion": ["lambda": { _ in "{{planet}}" }],
            "Interpolation - Alternate Delimiters": ["lambda": { _ in "|planet| => {{planet}}" }],
            "Interpolation - Multiple Calls": ["lambda": { _ in String(calls.next()) }],
            "Escaping": ["lambda": { _ in ">" }],
            "Section": ["lambda": { text in text == "{{x}}" ? "yes" : "no" }],
            "Section - Expansion": ["lambda": { text in text + "{{planet}}" + text }],
            "Section - Alternate Delimiters": ["lambda": { text in text + "{{planet}} => |planet|" + text }],
            "Section - Multiple Calls": ["lambda": { text in "__\(text)__" }],
            "Inverted Section": ["lambda": { _ in "false" }],
        ]
    }()

    private struct SpecCase {
        let name: String
        let template: String
        let expected: String
        let data: Any
        let partials: [String: String]
    }

    private static func load(_ file: String) throws -> [SpecCase] {
        guard let url = Bundle.module.url(forResource: file, withExtension: "json", subdirectory: "spec") else {
            throw MustacheError.parse("spec file missing: \(file)", line: 0, column: 0)
        }
        let data = try Data(contentsOf: url)
        let object = try JSONSerialization.jsonObject(with: data)
        guard let top = object as? [String: Any], let tests = top["tests"] as? [[String: Any]] else {
            throw MustacheError.parse("bad spec file: \(file)", line: 0, column: 0)
        }
        return tests.map { t in
            SpecCase(
                name: t["name"] as? String ?? "?",
                template: t["template"] as? String ?? "",
                expected: t["expected"] as? String ?? "",
                data: t["data"] ?? NSNull(),
                partials: (t["partials"] as? [String: String]) ?? [:]
            )
        }
    }

    /// Renders one spec case through the real library API. Lambda cases carry
    /// their code as `!code` objects (a dict with `__tag__: "code"`); those are
    /// replaced with the Swift closures in `Self.lambdas` before rendering.
    private static func render(_ c: SpecCase) throws -> String {
        let template = try Template.parse(c.template)
        let partials = PartialResolver.dictionary(c.partials)
        return try template.render(data: substituteLambdas(c.data, for: c.name), partials: partials)
    }

    /// Replaces `!code` objects in `data` with the Swift closures for `name`.
    /// Only top-level keys are considered (the spec's lambda cases put the
    /// lambda at the top level).
    private static func substituteLambdas(_ data: Any, for name: String) -> Any {
        guard let dict = data as? [String: Any] else { return data }
        var out = dict
        for (key, value) in dict {
            if let code = value as? [String: Any], code["__tag__"] as? String == "code",
               let closure = Self.lambdas[name]?[key] {
                out[key] = closure
            }
        }
        return out
    }

    func testConformance() throws {
        var total = 0, passing = 0, expectedFail = 0
        for file in Self.specFiles {
            let cases = try Self.load(file)
            for c in cases {
                total += 1
                let expected = Self.expectedPassing[file]?.contains("*") == true
                    || Self.expectedPassing[file]?.contains(c.name) == true
                do {
                    let out = try Self.render(c)
                    if expected {
                        XCTAssertEqual(out, c.expected, "\(file): \(c.name)")
                        passing += 1
                    } else {
                        print("[expected-fail] \(file): \(c.name)")
                        expectedFail += 1
                    }
                } catch {
                    if expected {
                        XCTFail("\(file): \(c.name) threw: \(error)")
                    } else {
                        print("[expected-fail] \(file): \(c.name) — \(error)")
                        expectedFail += 1
                    }
                }
            }
        }
        print("conformance: \(total) cases, \(passing) passing, \(expectedFail) listed as expected failures")
    }
}
