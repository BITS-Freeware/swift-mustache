import XCTest
@testable import Mustache

/// M6: the printer is the inverse of the parser for the lossless grammar,
/// `Template` is `Sendable`, rendering is thread-safe, and the template
/// cache works.
///
/// The lossless grammar is: canonical tags (no extra whitespace inside the
/// delimiters), no comments, and no standalone tags. The random generator
/// below guarantees every tag is immediately followed by a non-whitespace
/// character and the template ends in non-whitespace text, so no tag is ever
/// standalone and the parser never drops or consumes anything. For such
/// templates `print(parse(s)) == s` exactly.
final class PrinterTests: XCTestCase {

    // MARK: - Deterministic RNG (SplitMix64)

    private struct SplitMix64 {
        var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
        mutating func int(_ n: Int) -> Int {
            Int(next() % UInt64(n))
        }
    }

    // MARK: - Lossless template generator

    /// A name that is a single identifier: no whitespace, no delimiters.
    private func name(_ rng: inout SplitMix64) -> String {
        let base = ["a", "b", "c", "x", "y", "z", "name", "item", "title", "body"]
        let pick = base[rng.int(base.count)]
        return rng.int(3) == 0 ? "\(pick)\(rng.int(10))" : pick
    }

    /// A run of literal text that can never contain an open delimiter `{{`
    /// and never ends in whitespace (so it can safely follow a tag and can
    /// safely terminate the template).
    private func text(_ rng: inout SplitMix64) -> String {
        let alphabet = Array("abcdefghij0123456789 \t")
        var s = ""
        let len = 1 + rng.int(6)
        for _ in 0..<len { s.append(alphabet[rng.int(alphabet.count)]) }
        // Guarantee the last character is non-whitespace.
        if s.last == " " || s.last == "\t" {
            s.append(alphabet[rng.int(10)])
        }
        return s
    }

    /// Generates one lossless template. `depth` bounds nesting.
    private func generate(depth: Int, rng: inout SplitMix64) -> String {
        var out = ""
        let count = 1 + rng.int(4)
        for _ in 0..<count {
            let kind = rng.int(8)
            switch kind {
            case 0, 1:
                // Escaped or unescaped variable.
                let n = name(&rng)
                out += rng.int(2) == 0 ? "{{\(n)}}" : "{{{\(n)}}}"
                out += text(&rng)
            case 2, 3:
                // Section or inverted section.
                let n = name(&rng)
                let open = kind == 2 ? "{{#" : "{{^"
                out += open + n + "}}"
                if depth > 0 {
                    out += generate(depth: depth - 1, rng: &rng)
                } else {
                    out += text(&rng)
                }
                out += "{{/" + n + "}}"
                out += text(&rng)
            case 4:
                // Partial.
                out += "{{>" + name(&rng) + "}}"
                out += text(&rng)
            case 5:
                // Dynamic partial.
                out += "{{>*" + name(&rng) + "}}"
                out += text(&rng)
            case 6:
                // Block.
                let n = name(&rng)
                out += "{{$" + n + "}}"
                if depth > 0 {
                    out += generate(depth: depth - 1, rng: &rng)
                } else {
                    out += text(&rng)
                }
                out += "{{/" + n + "}}"
                out += text(&rng)
            default:
                // Parent.
                let n = name(&rng)
                out += "{{<" + n + "}}"
                if depth > 0 {
                    out += generate(depth: depth - 1, rng: &rng)
                } else {
                    out += text(&rng)
                }
                out += "{{/" + n + "}}"
                out += text(&rng)
            }
        }
        return out
    }

    // MARK: - Round trip

    func testOneThousandSeededTemplatesRoundTrip() throws {
        let data: [String: Any] = [
            "a": "A", "b": "B", "c": "C", "x": "X", "y": "Y", "z": "Z",
            "name": "Name", "item": "Item", "title": "Title", "body": "Body",
            "list": ["1", "2"], "flag": true,
        ]
        let partials = PartialResolver.dictionary([
            "a": "PA", "b": "PB", "c": "PC", "x": "PX", "y": "PY", "z": "PZ",
            "name": "PN", "item": "PI", "title": "PT", "body": "PBd",
        ])

        for seed in 0..<1000 {
            var rng = SplitMix64(seed: UInt64(seed))
            let original = generate(depth: 3, rng: &rng)

            let parsed = try Template.parse(original)
            let printed = parsed.printed()

            XCTAssertEqual(printed, original,
                           "round trip failed for seed \(seed)\noriginal: \(original)\nprinted:  \(printed)")

            // Rendering is the same before and after the round trip.
            let before = try parsed.render(data: data, partials: partials)
            let reparsed = try Template.parse(printed)
            let after = try reparsed.render(data: data, partials: partials)
            XCTAssertEqual(before, after, "render changed for seed \(seed)")
        }
    }

    // MARK: - Hand-written lossless cases

    func testSetDelimitersRoundTrip() throws {
        // A set-delimiters tag in canonical form round trips exactly.
        let s = "{{= <#> #>=}}<#>x#>}"
        let parsed = try Template.parse(s)
        XCTAssertEqual(parsed.printed(), s)
    }

    func testPrinterEmitsCanonicalForms() throws {
        // Canonical spellings round trip exactly. (The ampersand form
        // `{{&z}}` is a different spelling of the same unescaped node and is
        // normalized to `{{{z}}}`; see testAmpersandNormalizesToTriple.)
        let s = "a{{x}}b{{{y}}}c{{#s}}e{{/s}}f{{^i}}g{{/i}}h{{>p}}i{{>*q}}j{{$b}}k{{/b}}l{{<pp}}m{{/pp}}n"
        let parsed = try Template.parse(s)
        XCTAssertEqual(parsed.printed(), s)
    }

    func testAmpersandNormalizesToTriple() throws {
        // `{{&z}}` and `{{{z}}}` parse to the same unescaped variable; the
        // printer emits the canonical triple-mustache form.
        let a = try Template.parse("{{&z}}")
        let b = try Template.parse("{{{z}}}")
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.printed(), "{{{z}}}")
    }

    // MARK: - Sendable / thread-safe rendering

    func testRenderFromManyTasks() throws {
        let template = try Template.parse("Hello {{name}}! {{#items}}[{{.}}]{{/items}}")
        let data: [String: Any] = ["name": "world", "items": ["a", "b", "c"]]
        let expected = try template.render(data: data)

        // Render the one shared (Sendable) template from many threads at once.
        var results = [String](repeating: "", count: 64)
        DispatchQueue.concurrentPerform(iterations: 64) { i in
            results[i] = try! template.render(data: data)
        }
        for r in results {
            XCTAssertEqual(r, expected)
        }
    }

    func testTemplateIsSendableAcrossTasks() throws {
        // A Template is a Sendable value: it can be copied into a detached
        // task and rendered there without data races.
        let template = try Template.parse("{{x}}")
        let data: [String: Any] = ["x": "ok"]
        let expected = try template.render(data: data)

        let semaphore = DispatchSemaphore(value: 0)
        var got = ""
        Task.detached {
            got = try! template.render(data: data)
            semaphore.signal()
        }
        semaphore.wait()
        XCTAssertEqual(got, expected)
    }

    // MARK: - Template cache

    func testCacheParsesOnce() throws {
        var parseCount = 0
        let cache = TemplateCache { name in
            parseCount += 1
            return "Hello {{\(name)}}"
        }
        let t1 = try cache.template(named: "a")
        let t2 = try cache.template(named: "a")
        XCTAssertTrue(t1 == t2)
        XCTAssertEqual(parseCount, 1, "the resolver should be called once, not per lookup")
        XCTAssertEqual(cache.count, 1)
    }

    func testCacheRegister() throws {
        let cache = TemplateCache()
        let t = try cache.register("Hi {{n}}", named: "greet")
        let greetData: [String: Any] = ["n": "there"]
        XCTAssertEqual(try t.render(data: greetData), "Hi there")
        let again = try cache.template(named: "greet")
        XCTAssertTrue(again == t)
        XCTAssertEqual(cache.count, 1)
    }

    func testCacheUnknownNameThrows() {
        let cache = TemplateCache()
        XCTAssertThrowsError(try cache.template(named: "nope")) {
            XCTAssertEqual($0 as? MustacheError, .notImplemented("no template named nope"))
        }
    }

    func testCacheConcurrentAccess() throws {
        let sources = (0..<32).reduce(into: [String: String]()) { $0["t\($1)"] = "V\($1) {{t\($1)}}" }
        let cache = TemplateCache(resolver: .dictionary(sources))

        // Many threads look up and render from the shared cache at once.
        var results = [Bool](repeating: true, count: 64)
        DispatchQueue.concurrentPerform(iterations: 64) { i in
            do {
                for j in 0..<32 {
                    let t = try cache.template(named: "t\(j)")
                    let d: [String: Any] = ["t\(j)": "x"]
                    let out = try t.render(data: d)
                    guard out.hasPrefix("V\(j)") else { results[i] = false; return }
                }
            } catch {
                results[i] = false
            }
        }
        for r in results { XCTAssertTrue(r) }
        XCTAssertEqual(cache.count, 32)
    }
}
