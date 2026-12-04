import XCTest
import Mustache

/// Temporary: verifies every example in README.md produces the claimed output.
final class ReadmeExampleTests: XCTestCase {
    func testQuickStart() throws {
        let t = try Template.parse("Hello, {{name}}!")
        XCTAssertEqual(try t.render(data: ["name": "alice"]), "Hello, alice!")
    }

    func testInterpolation() throws {
        let t = try Template.parse("{{escaped}} / {{{unescaped}}}")
        XCTAssertEqual(try t.render(data: ["escaped": "<a>", "unescaped": "<a>"]), "&lt;a&gt; / <a>")
    }

    func testSection() throws {
        let t = try Template.parse("{{#items}}[{{.}}]{{/items}}")
        XCTAssertEqual(try t.render(data: ["items": ["a", "b", "c"]]), "[a][b][c]")
    }

    func testInverted() throws {
        let t = try Template.parse("{{^items}}empty{{/items}}")
        XCTAssertEqual(try t.render(data: ["items": [Any]()]), "empty")
    }

    func testPartial() throws {
        let partials = PartialResolver.dictionary(["row": "<tr><td>{{name}}</td></tr>"])
        let t = try Template.parse("<table>{{#rows}}{{>row}}{{/rows}}</table>")
        XCTAssertEqual(
            try t.render(data: ["rows": [["name": "alice"]]], partials: partials),
            "<table><tr><td>alice</td></tr></table>"
        )
    }

    func testDynamicPartial() throws {
        let partials = PartialResolver.dictionary(["a": "A", "b": "B"])
        let t = try Template.parse("{{>*which}}")
        XCTAssertEqual(try t.render(data: ["which": "b"], partials: partials), "B")
    }

    func testInheritance() throws {
        let partials = PartialResolver.dictionary([
            "page": "<html><body>{{$content}}default{{/content}}</body></html>",
        ])
        // Child overrides the block.
        let t = try Template.parse("{{<page}}{{$content}}<p>hi</p>{{/content}}{{/page}}")
        XCTAssertEqual(
            try t.render(data: [:], partials: partials),
            "<html><body><p>hi</p></body></html>"
        )
        // No override: the parent's default content is used.
        let t2 = try Template.parse("{{<page}}{{/page}}")
        XCTAssertEqual(
            try t2.render(data: [:], partials: partials),
            "<html><body>default</body></html>"
        )
    }

    func testLambda() throws {
        let data: [String: Any] = ["upper": { (s: String) in s.uppercased() }]
        let t = try Template.parse("{{#upper}}hello{{/upper}}")
        XCTAssertEqual(try t.render(data: data), "HELLO")
    }

    func testSetDelimiters() throws {
        let t = try Template.parse("{{=<% %>=}}<% name %>")
        XCTAssertEqual(try t.render(data: ["name": "alice"]), "alice")
    }

    func testReuse() throws {
        let t = try Template.parse("Hello, {{name}}!")
        XCTAssertEqual(try t.render(data: ["name": "alice"]), "Hello, alice!")
        XCTAssertEqual(try t.render(data: ["name": "bob"]), "Hello, bob!")
    }

    func testCache() throws {
        let cache = TemplateCache(resolver: PartialResolver.dictionary([
            "greeting": "Hello, {{name}}!",
        ]))
        let t = try cache.template(named: "greeting")
        XCTAssertEqual(try t.render(data: ["name": "alice"]), "Hello, alice!")
    }
}
