import XCTest
@testable import Mustache

/// M1: the parser turns a template into a tree of nodes.
///
/// Each tag type is covered, and each error carries a line and column.
final class ParserTests: XCTestCase {
    private let p = Parser()

    private func parse(_ s: String) throws -> [Node] {
        try p.parse(s).nodes
    }

    // MARK: - Tag types

    func testText() throws {
        XCTAssertEqual(try parse("hello"), [.text("hello")])
    }

    func testEscapedVariable() throws {
        XCTAssertEqual(
            try parse("{{x}}"),
            [.variable(name: "x", escaped: true, line: 1, column: 1)]
        )
    }

    func testTripleStashVariable() throws {
        XCTAssertEqual(
            try parse("{{{x}}}"),
            [.variable(name: "x", escaped: false, line: 1, column: 1)]
        )
    }

    func testAmpersandVariable() throws {
        XCTAssertEqual(
            try parse("{{&x}}"),
            [.variable(name: "x", escaped: false, line: 1, column: 1)]
        )
    }

    func testDottedName() throws {
        XCTAssertEqual(
            try parse("{{a.b.c}}"),
            [.variable(name: "a.b.c", escaped: true, line: 1, column: 1)]
        )
    }

    func testImplicitIterator() throws {
        XCTAssertEqual(
            try parse("{{.}}"),
            [.variable(name: ".", escaped: true, line: 1, column: 1)]
        )
    }

    func testSection() throws {
        XCTAssertEqual(
            try parse("{{#x}}body{{/x}}"),
            [.section(name: "x", inverted: false, body: [.text("body")], bodyText: "body", line: 1, column: 1)]
        )
    }

    func testInvertedSection() throws {
        XCTAssertEqual(
            try parse("{{^x}}body{{/x}}"),
            [.section(name: "x", inverted: true, body: [.text("body")], bodyText: "body", line: 1, column: 1)]
        )
    }

    func testNestedSections() throws {
        XCTAssertEqual(
            try parse("{{#a}}{{#b}}x{{/b}}{{/a}}"),
            [.section(name: "a", inverted: false, body: [
                .section(name: "b", inverted: false, body: [.text("x")], bodyText: "x", line: 1, column: 7),
            ], bodyText: "{{#b}}x{{/b}}", line: 1, column: 1)]
        )
    }

    func testCommentIsDropped() throws {
        XCTAssertEqual(try parse("a{{!note}}b"), [.text("ab")])
    }

    func testPartial() throws {
        XCTAssertEqual(
            try parse("{{>header}}"),
            [.partial(name: "header", indent: "", line: 1, column: 1)]
        )
    }

    func testSetDelimiters() throws {
        // After the set-delimiter tag the new delimiters are used. The tag is
        // a structural node (it emits no output) that the renderer uses to
        // track the active delimiters when re-parsing lambda output.
        XCTAssertEqual(
            try parse("{{=<% %>=}}<%x%>"),
            [
                .setDelimiters(open: "<%", close: "%>", line: 1, column: 1),
                .variable(name: "x", escaped: true, line: 1, column: 12),
            ]
        )
    }

    func testMixed() throws {
        XCTAssertEqual(
            try parse("a{{x}}b{{#y}}c{{/y}}d{{!e}}{{>f}}"),
            [
                .text("a"),
                .variable(name: "x", escaped: true, line: 1, column: 2),
                .text("b"),
                .section(name: "y", inverted: false, body: [.text("c")], bodyText: "c", line: 1, column: 8),
                .text("d"),
                .partial(name: "f", indent: "", line: 1, column: 28),
            ]
        )
    }

    // MARK: - Standalone lines

    func testStandaloneCommentDropsLine() throws {
        XCTAssertEqual(try parse("a\n{{!x}}\nb"), [.text("a\nb")])
    }

    func testStandaloneSectionDropsLines() throws {
        // The section's own lines are dropped; the body keeps its newline.
        XCTAssertEqual(
            try parse("a\n{{#x}}\nb\n{{/x}}\nc"),
            [
                .text("a\n"),
                .section(name: "x", inverted: false, body: [.text("b\n")], bodyText: "b\n", line: 2, column: 1),
                .text("c"),
            ]
        )
    }

    func testNonStandaloneKeepsLine() throws {
        // Text on the same line as the tag: not standalone, line kept.
        XCTAssertEqual(
            try parse("a {{!x}}\nb"),
            [.text("a \nb")]
        )
    }

    // MARK: - Errors

    private func assertParseError(
        _ template: String, _ message: String, line: Int, column: Int,
        file: StaticString = #filePath, lineNo: UInt = #line
    ) throws {
        do {
            _ = try p.parse(template)
            XCTFail("expected parse error, got success", file: file, line: lineNo)
        } catch let error as MustacheError {
            guard case .parse(let got, let l, let c) = error else {
                XCTFail("wrong error type: \(error)", file: file, line: lineNo)
                return
            }
            XCTAssertEqual(got, message, file: file, line: lineNo)
            XCTAssertEqual(l, line, file: file, line: lineNo)
            XCTAssertEqual(c, column, file: file, line: lineNo)
        }
    }

    func testUnclosedTag() throws {
        try assertParseError("{{x", "unclosed tag", line: 1, column: 1)
    }

    func testUnclosedSection() throws {
        try assertParseError("{{#x}}body", "unclosed section {{#x}}", line: 1, column: 1)
    }

    func testMismatchedClosingTag() throws {
        try assertParseError("{{#x}}body{{/y}}", "mismatched closing tag {{/y}}, expected {{/x}}", line: 1, column: 11)
    }

    func testUnexpectedClosingTag() throws {
        try assertParseError("{{/x}}", "unexpected closing tag {{/x}}", line: 1, column: 1)
    }

    func testBadDelimiter() throws {
        try assertParseError("{{=}}", "bad set-delimiter tag", line: 1, column: 1)
    }

    func testUnclosedSetDelimiter() throws {
        try assertParseError("{{=x y", "unclosed set-delimiter tag", line: 1, column: 1)
    }

    func testEmptyTag() throws {
        try assertParseError("{{}}", "empty tag", line: 1, column: 1)
    }

    func testErrorLineAndColumn() throws {
        // The error points at the offending tag, on the right line.
        try assertParseError("a\nb\n{{x", "unclosed tag", line: 3, column: 1)
    }
}
