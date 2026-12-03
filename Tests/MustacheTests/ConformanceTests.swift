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
        // All delimiters cases except the two that use partials (M4).
        "delimiters": [
            "Pair Behavior", "Special Characters", "Sections", "Inverted Sections",
            "Surrounding Whitespace", "Outlying Whitespace (Inline)",
            "Standalone Tag", "Indented Standalone Tag", "Standalone Line Endings",
            "Standalone Without Previous Line", "Standalone Without Newline",
            "Pair with Padding",
        ],
    ]

    /// Swift equivalents of the lambda cases, keyed by test name, then by
    /// the name the case's data uses for the lambda. Filled in M5.
    static let lambdas: [String: [String: (String) -> String]] = [:]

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

    /// Renders one spec case through the real library API.
    private static func render(_ c: SpecCase) throws -> String {
        let template = try Template.parse(c.template)
        let partials = PartialResolver.dictionary(c.partials)
        return try template.render(data: c.data, partials: partials)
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
