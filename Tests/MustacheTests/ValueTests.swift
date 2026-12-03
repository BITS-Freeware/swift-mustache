import XCTest
@testable import Mustache

final class ValueTests: XCTestCase {
    // MARK: - Value construction

    func testString() {
        XCTAssertEqual(ValueBuilder.build("hello"), .string("hello"))
    }

    func testBool() {
        XCTAssertEqual(ValueBuilder.build(true), .bool(true))
        XCTAssertEqual(ValueBuilder.build(false), .bool(false))
    }

    func testInt() {
        XCTAssertEqual(ValueBuilder.build(42), .number(42))
        XCTAssertEqual(ValueBuilder.build(-7), .number(-7))
    }

    func testDouble() {
        XCTAssertEqual(ValueBuilder.build(3.14), .number(3.14))
    }

    func testNull() {
        XCTAssertEqual(ValueBuilder.build(NSNull()), .null)
    }

    func testList() {
        let v = ValueBuilder.build([1, 2, 3])
        XCTAssertEqual(v, .list([.number(1), .number(2), .number(3)]))
    }

    func testDict() {
        let v = ValueBuilder.build(["a": 1, "b": "x"])
        XCTAssertEqual(v, .dict(["a": .number(1), "b": .string("x")]))
    }

    func testNested() {
        let v = ValueBuilder.build(["outer": ["inner": "deep"]])
        XCTAssertEqual(v, .dict(["outer": .dict(["inner": .string("deep")])]))
    }

    // MARK: - isFalsey

    func testFalseyNull() {
        XCTAssertTrue(Value.null.isFalsey)
    }

    func testFalseyFalse() {
        XCTAssertTrue(Value.bool(false).isFalsey)
    }

    func testFalseyEmptyList() {
        XCTAssertTrue(Value.list([]).isFalsey)
    }

    func testTruthyTrue() {
        XCTAssertFalse(Value.bool(true).isFalsey)
    }

    func testTruthyNonEmptyList() {
        XCTAssertFalse(Value.list([.string("x")]).isFalsey)
    }

    func testTruthyString() {
        XCTAssertFalse(Value.string("").isFalsey)
    }

    func testTruthyNumber() {
        XCTAssertFalse(Value.number(0).isFalsey)
    }

    func testTruthyDict() {
        XCTAssertFalse(Value.dict([:]).isFalsey)
    }

    // MARK: - renderText

    func testRenderString() {
        XCTAssertEqual(Value.string("hi").renderText, "hi")
    }

    func testRenderInt() {
        XCTAssertEqual(Value.number(42).renderText, "42")
    }

    func testRenderDecimal() {
        XCTAssertEqual(Value.number(3.14).renderText, "3.14")
    }

    func testRenderBool() {
        XCTAssertEqual(Value.bool(true).renderText, "true")
        XCTAssertEqual(Value.bool(false).renderText, "false")
    }

    func testRenderNull() {
        XCTAssertEqual(Value.null.renderText, "")
    }

    func testRenderList() {
        XCTAssertEqual(Value.list([.string("a")]).renderText, "")
    }

    func testRenderDict() {
        XCTAssertEqual(Value.dict(["a": .string("b")]).renderText, "")
    }
}

final class ContextTests: XCTestCase {
    // MARK: - Basic lookup

    func testSimpleLookup() {
        let ctx = Context(root: .dict(["name": .string("alice")]))
        XCTAssertEqual(ctx.lookup("name"), .string("alice"))
    }

    func testMissingKey() {
        let ctx = Context(root: .dict(["name": .string("alice")]))
        XCTAssertNil(ctx.lookup("missing"))
    }

    // MARK: - Dotted names

    func testDottedName() {
        let ctx = Context(root: .dict([
            "user": .dict(["name": .string("bob")])
        ]))
        XCTAssertEqual(ctx.lookup("user.name"), .string("bob"))
    }

    func testDottedNameMissing() {
        let ctx = Context(root: .dict([
            "user": .dict(["name": .string("bob")])
        ]))
        XCTAssertNil(ctx.lookup("user.missing"))
    }

    func testDottedNameThroughNonDict() {
        let ctx = Context(root: .dict([
            "user": .string("notadict")
        ]))
        XCTAssertNil(ctx.lookup("user.name"))
    }

    func testDeeplyNested() {
        let ctx = Context(root: .dict([
            "a": .dict([
                "b": .dict([
                    "c": .string("deep")
                ])
            ])
        ]))
        XCTAssertEqual(ctx.lookup("a.b.c"), .string("deep"))
    }

    // MARK: - Implicit iterator

    func testImplicitIterator() {
        let ctx = Context(root: .dict(["items": .list([.string("x")])]))
        let pushed = ctx.pushing(.string("x"))
        XCTAssertEqual(pushed.lookup("."), .string("x"))
    }

    func testImplicitIteratorIsTopOfStack() {
        let ctx = Context(root: .dict(["name": .string("root")]))
        let pushed = ctx.pushing(.dict(["name": .string("inner")]))
        XCTAssertEqual(pushed.lookup("."), .dict(["name": .string("inner")]))
    }

    // MARK: - Stack search order

    func testTopOfStackWins() {
        let root: Value = .dict(["name": .string("root")])
        let inner: Value = .dict(["name": .string("inner")])
        let ctx = Context(root: root).pushing(inner)
        // The inner dict is on top, so its "name" wins.
        XCTAssertEqual(ctx.lookup("name"), .string("inner"))
    }

    func testFallsThroughToRoot() {
        let root: Value = .dict(["name": .string("root"), "other": .string("o")])
        let inner: Value = .dict(["name": .string("inner")])
        let ctx = Context(root: root).pushing(inner)
        // "other" is not in the inner dict, so it falls through to root.
        XCTAssertEqual(ctx.lookup("other"), .string("o"))
    }

    func testNonDictContextIsSkipped() {
        let root: Value = .dict(["name": .string("root")])
        let ctx = Context(root: root).pushing(.string("scalar"))
        // The scalar on top is not a dict, so lookup falls through to root.
        XCTAssertEqual(ctx.lookup("name"), .string("root"))
    }

    // MARK: - Pushing

    func testPushingIsImmutable() {
        let root: Value = .dict(["a": .string("1")])
        let ctx = Context(root: root)
        let pushed = ctx.pushing(.dict(["b": .string("2")]))
        // Original context is unchanged.
        XCTAssertNil(ctx.lookup("b"))
        XCTAssertEqual(pushed.lookup("b"), .string("2"))
    }

    func testCurrent() {
        let ctx = Context(root: .dict(["a": .string("1")]))
        XCTAssertEqual(ctx.current, .dict(["a": .string("1")]))
        let pushed = ctx.pushing(.string("top"))
        XCTAssertEqual(pushed.current, .string("top"))
    }
}
