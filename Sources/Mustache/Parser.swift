import Foundation

/// Parses Mustache templates into a `Template` tree.
///
/// The parser is a single pass over the template text. It tracks line and
/// column so parse errors can point at the offending tag.
public struct Parser {
    public init() {}

    /// Parses `text` into a template tree.
    ///
    /// - Throws: `MustacheError.parse` with a 1-based line and column when a
    ///   tag is unclosed, a section is not matched, or a delimiter tag is bad.
    public func parse(_ text: String) throws -> Template {
        var p = ParseState(text: text)
        let nodes = try p.parseNodes(closing: nil)
        return Template(nodes: nodes)
    }

    /// Parses `text` with the given initial delimiters (used to re-parse
    /// lambda output with the delimiters active at the lambda's position).
    func parse(_ text: String, open: String, close: String) throws -> [Node] {
        var p = ParseState(text: text, open: open, close: close)
        return try p.parseNodes(closing: nil)
    }
}

/// Mutable parse state: position, current delimiters and the text.
private struct ParseState {
    let chars: [Character]
    var open: String
    var close: String
    var i: Int

    init(text: String, open: String = "{{", close: String = "}}") {
        self.chars = Array(text)
        self.open = open
        self.close = close
        self.i = 0
    }

    func fail(_ message: String, at: Int? = nil) -> MustacheError {
        let (line, column) = position(at: at ?? i)
        return MustacheError.parse(message, line: line, column: column)
    }

    func failAt(_ message: String, line: Int, column: Int) -> MustacheError {
        MustacheError.parse(message, line: line, column: column)
    }

    /// The 1-based (line, column) of the character at index `idx`.
    func position(at idx: Int) -> (line: Int, column: Int) {
        var l = 1, lastNewline = -1
        for (k, c) in chars[0..<idx].enumerated() {
            if c == "\n" { l += 1; lastNewline = k }
        }
        return (l, idx - lastNewline)
    }

    /// True if the text at `i` starts with `s`.
    func at(_ s: String) -> Bool {
        let a = Array(s)
        guard i + a.count <= chars.count else { return false }
        for k in 0..<a.count where chars[i + k] != a[k] { return false }
        return true
    }

    /// Finds the next occurrence of `s` at or after `i`, or nil.
    func indexOf(_ s: String) -> Int? {
        let a = Array(s)
        var j = i
        while j + a.count <= chars.count {
            var ok = true
            for k in 0..<a.count where chars[j + k] != a[k] { ok = false; break }
            if ok { return j }
            j += 1
        }
        return nil
    }

    /// The classified tag at the current position (which must start with
    /// `open`). Advances `i` past the tag.
    enum Tag {
        case variable(name: String, escaped: Bool, line: Int, column: Int)
        case partial(name: String, line: Int, column: Int)
        /// A dynamic partial `{{>*name}}` (dynamic-names module). The dotted
        /// name is resolved once against the context; the resulting string
        /// is the partial name.
        case dynamicPartial(name: String, line: Int, column: Int)
        case comment
        case setDelimiters(open: String, close: String, line: Int, column: Int)
        case sectionStart(name: String, inverted: Bool, line: Int, column: Int)
        /// A block start `{{$name}}` (inheritance module).
        case blockStart(name: String, line: Int, column: Int)
        /// A parent start `{{<name}}` (inheritance module).
        case parentStart(name: String, line: Int, column: Int)
        case endSection(name: String)

        /// Standalone tags may have their whole line removed.
        var standaloneEligible: Bool {
            switch self {
            case .comment, .setDelimiters, .sectionStart, .blockStart, .parentStart, .endSection, .partial, .dynamicPartial:
                return true
            case .variable:
                return false
            }
        }
    }

    mutating func parseTag() throws -> Tag {
        let tagStart = i
        i += open.count
        // Optional triple-stash / unescaped openers: {{{ or {{&.
        var unescaped = false
        if at("{") { i += 1; unescaped = true }
        if at("&") { i += 1; unescaped = true }

        // Set-delimiter tag: {{= ... =}}
        if at("=") {
            i += 1
            guard let closeIdx = indexOf(close) else {
                throw fail("unclosed set-delimiter tag", at: tagStart)
            }
            var content = String(chars[i..<closeIdx])
            // The format is {{= NEW =}}; strip the trailing '='.
            if content.hasSuffix("=") { content.removeLast() }
            while content.first == " " || content.first == "\t" { content.removeFirst() }
            while content.last == " " || content.last == "\t" { content.removeLast() }
            let parts = content.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
            guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else {
                throw fail("bad set-delimiter tag", at: tagStart)
            }
            i = closeIdx + close.count
            let pos = position(at: tagStart)
            return .setDelimiters(open: parts[0], close: parts[1], line: pos.line, column: pos.column)
        }

        // Read the tag content up to the closing delimiter.
        guard let closeIdx = indexOf(close) else {
            throw fail("unclosed tag", at: tagStart)
        }
        let content = String(chars[i..<closeIdx])
        i = closeIdx + close.count

        // Triple-stash closer: }}}
        if unescaped && at("}") { i += 1 }

        let pos = position(at: tagStart)
        let line = pos.line
        let column = pos.column

        // Classify the content.
        var name = content
        guard let first = name.first else {
            throw fail("empty tag", at: tagStart)
        }
        switch first {
        case "#":
            name = String(name.dropFirst()).trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { throw fail("empty section name", at: tagStart) }
            return .sectionStart(name: name, inverted: false, line: line, column: column)
        case "^":
            name = String(name.dropFirst()).trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { throw fail("empty section name", at: tagStart) }
            return .sectionStart(name: name, inverted: true, line: line, column: column)
        case "/":
            let n = String(name.dropFirst()).trimmingCharacters(in: .whitespaces)
            guard !n.isEmpty else { throw fail("empty closing tag", at: tagStart) }
            return .endSection(name: n)
        case "!":
            return .comment
        case ">":
            let n = String(name.dropFirst()).trimmingCharacters(in: .whitespaces)
            guard !n.isEmpty else { throw fail("empty partial name", at: tagStart) }
            // A leading `*` marks a dynamic partial (dynamic-names module):
            // the dotted name after the `*` is resolved once against the
            // context; the resulting string is the partial name.
            if n.hasPrefix("*") {
                let dyn = String(n.dropFirst()).trimmingCharacters(in: .whitespaces)
                guard !dyn.isEmpty else { throw fail("empty dynamic partial name", at: tagStart) }
                return .dynamicPartial(name: dyn, line: line, column: column)
            }
            return .partial(name: n, line: line, column: column)
        case "$":
            let n = String(name.dropFirst()).trimmingCharacters(in: .whitespaces)
            guard !n.isEmpty else { throw fail("empty block name", at: tagStart) }
            return .blockStart(name: n, line: line, column: column)
        case "<":
            let n = String(name.dropFirst()).trimmingCharacters(in: .whitespaces)
            guard !n.isEmpty else { throw fail("empty parent name", at: tagStart) }
            return .parentStart(name: n, line: line, column: column)
        case "&":
            name = String(name.dropFirst()).trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { throw fail("empty variable name", at: tagStart) }
            return .variable(name: name, escaped: false, line: line, column: column)
        default:
            break
        }
        name = name.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { throw fail("empty tag", at: tagStart) }
        return .variable(name: name, escaped: !unescaped, line: line, column: column)
    }

    /// Parses nodes until the closing tag matching `closing` (a section
    /// name), or the end of the text when `closing` is nil.
    ///
    /// `sectionTag` and `sectionStart` describe the enclosing section and are
    /// used only for the "unclosed section" error.
    mutating func parseNodes(
        closing: String?,
        sectionTag: String? = nil,
        sectionStart: (line: Int, column: Int)? = nil,
        closingStandalone: Bool = true
    ) throws -> [Node] {
        var nodes: [Node] = []
        var textStart = i

        while i < chars.count {
            if at(open) {
                let tagStart = i
                let tag = try parseTag()

                // Standalone-line rule: a tag whose line contains only
                // whitespace (and the tag) drops the whole line.
                //
                // `chars` is [Character], so a CRLF is a single grapheme
                // cluster (not == "\n"). A line ending is any of "\n", "\r\n"
                // or "\r".
                func isLineEnding(_ c: Character) -> Bool {
                    c == "\n" || c == "\r\n" || c == "\r"
                }
                var lineStart = tagStart
                // Walk back to the start of the tag's line in the original
                // text. This is unbounded (not limited to `contextStart`) so
                // that a tag on the same line as an enclosing opening tag
                // (e.g. `{{#x}} {{! c }}`) is correctly NOT standalone: the
                // walk-back sees the opening tag and `beforeIsWS` is false.
                while lineStart > 0 && !isLineEnding(chars[lineStart - 1]) { lineStart -= 1 }
                let before = String(chars[lineStart..<tagStart])
                // `before` holds the line content before the tag on the same
                // line; it never contains a line ending (lineStart is right
                // after the last one).
                let beforeIsWS = before.allSatisfy { $0 == " " || $0 == "\t" }
                var j = i
                var afterIsWS = true
                while j < chars.count && !isLineEnding(chars[j]) {
                    if chars[j] != " " && chars[j] != "\t" { afterIsWS = false; break }
                    j += 1
                }
                let atEnd = j >= chars.count
                var standalone = beforeIsWS && afterIsWS
                    && (at("\n") || at("\r\n") || at("\r") || atEnd) && tag.standaloneEligible
                // A block/parent closing tag is not standalone-eligible: the
                // block/parent case manages its own line-ending handling (the
                // line ending after the closing tag belongs to the enclosing
                // text, not the construct).
                if !closingStandalone, case .endSection = tag {
                    standalone = false
                }

                if standalone {
                    if lineStart > textStart {
                        nodes.append(.text(String(chars[textStart..<lineStart])))
                    }
                    // Consume the tag's own line ending (if any) so the whole
                    // standalone line is dropped. Each line ending is a single
                    // Character in `chars` (a CRLF is one grapheme cluster).
                    if at("\r\n") || at("\n") || at("\r") { i += 1 }
                } else {
                    if tagStart > textStart {
                        nodes.append(.text(String(chars[textStart..<tagStart])))
                    }
                }

                switch tag {
                case .variable(let name, let escaped, let line, let column):
                    nodes.append(.variable(name: name, escaped: escaped, line: line, column: column))
                case .partial(let name, let line, let column):
                    // When the partial is standalone, remember its line's
                    // leading whitespace so the renderer can re-indent the
                    // partial's source (the spec's "Standalone Indentation").
                    nodes.append(.partial(name: name, indent: standalone ? before : "", line: line, column: column))
                case .dynamicPartial(let name, let line, let column):
                    nodes.append(.dynamicPartial(name: name, indent: standalone ? before : "", line: line, column: column))
                case .comment:
                    break
                case .setDelimiters(let o, let c, let line, let column):
                    open = o
                    close = c
                    nodes.append(.setDelimiters(open: o, close: c, line: line, column: column))
                case .sectionStart(let name, let inverted, let line, let column):
                    let bodyStart = i
                    let body = try parseNodes(
                        closing: name,
                        sectionTag: inverted ? "{{^\(name)}}" : "{{#\(name)}}",
                        sectionStart: (line, column)
                    )
                    // bodyText is the raw text between the section tags, minus
                    // the closing tag. After parseNodes returns, i is right
                    // after the closing tag — and, when the closing tag was
                    // standalone, also past the line ending the standalone
                    // logic consumed. Strip the closing tag and any single
                    // trailing line ending that follows it.
                    let bodyEnd = i
                    var bodyText = String(chars[bodyStart..<bodyEnd])
                    let closeTag = open + "/" + name + close
                    for suffix in [closeTag + "\r\n", closeTag + "\n", closeTag + "\r", closeTag] {
                        if bodyText.hasSuffix(suffix) {
                            bodyText = String(bodyText.dropLast(suffix.count))
                            break
                        }
                    }
                    nodes.append(.section(name: name, inverted: inverted, body: body, bodyText: bodyText, line: line, column: column))
                case .blockStart(let name, let line, let column):
                    let bodyStart = i
                    let body = try parseNodes(closing: name, sectionTag: "{{$\(name)}}", sectionStart: (line, column), closingStandalone: false)
                    let bodyEnd = i
                    var bodyText = String(chars[bodyStart..<bodyEnd])
                    let closeTag = open + "/" + name + close
                    for suffix in [closeTag + "\r\n", closeTag + "\n", closeTag + "\r", closeTag] {
                        if bodyText.hasSuffix(suffix) {
                            bodyText = String(bodyText.dropLast(suffix.count))
                            break
                        }
                    }
                    // A block is standalone when the WHOLE construct
                    // `{{$name}}...{{/name}}` sits on a line by itself: the
                    // opening tag's line is whitespace-only before the tag,
                    // and the closing tag is followed only by whitespace and
                    // then a line ending (or end of text). This matches the
                    // parent-tag rule and handles empty-body blocks
                    // (`{{$b}}{{/b}}`), where the opening tag is immediately
                    // followed by the closing tag (not a line ending). When
                    // standalone, the opening tag's leading whitespace is the
                    // block's indent, and the indent whitespace preceding the
                    // opening tag is removed from the text before it. The
                    // construct's own line ending is NOT consumed here (the
                    // opening tag's line ending is part of the block body);
                    // the renderer re-indents the override to the block's
                    // indent, which reproduces the line ending.
                    var blockStandalone = false
                    if beforeIsWS {
                        var k = i
                        while k < chars.count && (chars[k] == " " || chars[k] == "\t") { k += 1 }
                        let followedByLineEnd = at("\r\n") || at("\n") || at("\r") || k >= chars.count
                        if followedByLineEnd {
                            blockStandalone = true
                        }
                    }
                    if blockStandalone, !before.isEmpty, case .text(let s)? = nodes.last, s.hasSuffix(before) {
                        nodes[nodes.count - 1] = .text(String(s.dropLast(before.count)))
                    }
                    // The construct's own line ending (after the closing tag)
                    // is the enclosing text's, not the construct's: the
                    // construct's line ending is already inside the body (the
                    // line ending after the opening tag, before the closing
                    // tag). So it is never consumed here — consuming it would
                    // drop the parent's trailing newline.
                    nodes.append(.block(name: name, body: body, bodyText: bodyText, indent: before, standalone: blockStandalone, line: line, column: column))
                case .parentStart(let name, let line, let column):
                    let bodyStart = i
                    let body = try parseNodes(closing: name, sectionTag: "{{<\(name)}}", sectionStart: (line, column), closingStandalone: false)
                    let bodyEnd = i
                    var bodyText = String(chars[bodyStart..<bodyEnd])
                    let closeTag = open + "/" + name + close
                    for suffix in [closeTag + "\r\n", closeTag + "\n", closeTag + "\r", closeTag] {
                        if bodyText.hasSuffix(suffix) {
                            bodyText = String(bodyText.dropLast(suffix.count))
                            break
                        }
                    }
                    // A parent is standalone when the WHOLE construct
                    // `{{<name}}...{{/name}}` sits on a line by itself: the
                    // opening tag's line is whitespace-only before the tag,
                    // and the closing tag is followed only by whitespace and
                    // then a line ending (or end of text). The opening and
                    // closing tags need not be on separate lines. When
                    // standalone, the opening tag's leading whitespace is the
                    // parent's indent, the construct's own line ending is
                    // dropped, and the indent whitespace preceding the opening
                    // tag is removed from the text before it.
                    var parentStandalone = false
                    var parentIndent = ""
                    if beforeIsWS {
                        // The closing tag must be followed only by whitespace
                        // and then a line ending (or end of text) for the
                        // whole construct to be standalone.
                        var k = i
                        while k < chars.count && (chars[k] == " " || chars[k] == "\t") { k += 1 }
                        let followedByLineEnd = at("\r\n") || at("\n") || at("\r") || k >= chars.count
                        if followedByLineEnd {
                            parentStandalone = true
                            parentIndent = before
                            // Consume the construct's line ending so the whole
                            // standalone line is dropped.
                            if at("\r\n") || at("\n") || at("\r") { i += 1 }
                        }
                    }
                    if parentStandalone, !before.isEmpty, case .text(let s)? = nodes.last, s.hasSuffix(before) {
                        nodes[nodes.count - 1] = .text(String(s.dropLast(before.count)))
                    }
                    nodes.append(.parent(name: name, body: body, bodyText: bodyText, indent: parentStandalone ? parentIndent : "", line: line, column: column))
                case .endSection(let name):
                    if let closing {
                        if name == closing {
                            return Self.merge(nodes)
                        }
                        throw fail("mismatched closing tag {{/\(name)}}, expected {{/\(closing)}}", at: tagStart)
                    }
                    throw fail("unexpected closing tag {{/\(name)}}", at: tagStart)
                }
                textStart = i
            } else {
                i += 1
            }
        }

        if i > textStart { nodes.append(.text(String(chars[textStart..<i]))) }
        if let closing {
            let tag = sectionTag ?? "{{#\(closing)}}"
            let (l, c) = sectionStart ?? (1, 1)
            throw failAt("unclosed section \(tag)", line: l, column: c)
        }
        return Self.merge(nodes)
    }

    /// Merges adjacent text nodes so the tree has no two text nodes in a row.
    static func merge(_ nodes: [Node]) -> [Node] {
        var out: [Node] = []
        for n in nodes {
            if case .text(let s) = n, case .text(let prev)? = out.last {
                out[out.count - 1] = .text(prev + s)
            } else {
                out.append(n)
            }
        }
        return out
    }
}
