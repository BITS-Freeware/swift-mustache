import Foundation

/// Renders a parsed template tree against a context.
///
/// The parser already applied the standalone-line rule. The renderer walks
/// the node tree, looks up values and emits text. HTML escaping is on for
/// `{{name}}` and off for `{{{name}}}` and `{{&name}}`. Set-delimiter nodes
/// update the delimiters used when re-parsing lambda output.
enum Renderer {
    /// Default maximum partial recursion depth.
    static let maxPartialDepth = 100

    /// Renders `nodes` against `context`, returning the output text.
    static func render(
        nodes: [Node],
        context: Context,
        partials: PartialResolver? = nil,
        depth: Int = 0
    ) throws -> String {
        var out = ""
        var delims: (open: String, close: String) = ("{{", "}}")
        try renderNodes(nodes, context: context, partials: partials, depth: depth, delims: &delims, overrides: [:], into: &out)
        return out
    }

    private static func renderNodes(
        _ nodes: [Node],
        context: Context,
        partials: PartialResolver?,
        depth: Int,
        delims: inout (open: String, close: String),
        overrides: [String: [Node]],
        into out: inout String
    ) throws {
        for (idx, node) in nodes.enumerated() {
            try render(node, isLast: idx == nodes.count - 1, context: context, partials: partials, depth: depth, delims: &delims, overrides: overrides, into: &out)
        }
    }

    private static func render(
        _ node: Node,
        isLast: Bool,
        context: Context,
        partials: PartialResolver?,
        depth: Int,
        delims: inout (open: String, close: String),
        overrides: [String: [Node]],
        into out: inout String
    ) throws {
        switch node {
        case .text(let s):
            out += s

        case .variable(let name, let escaped, _, _):
            guard let value = context.lookup(name) else { return }
            switch value {
            case .lambda(let f):
                // A lambda variable: the lambda's output is re-parsed with
                // the DEFAULT delimiters (spec: interpolation lambdas render
                // against the default delimiters) and rendered with the
                // current context. If the tag is escaped, the rendered
                // result is HTML-escaped as a whole (spec "Escaping").
                let raw = f("")
                let reparsed = try parseWithDelims(raw, delims: ("{{", "}}"))
                var rendered = ""
                try renderNodes(reparsed, context: context, partials: partials, depth: depth, delims: &delims, overrides: overrides, into: &rendered)
                out += escaped ? escape(rendered) : rendered
            default:
                let text = value.renderText
                out += escaped ? escape(text) : text
            }

        case .section(let name, let inverted, let body, let bodyText, _, _):
            let value = context.lookup(name)
            if inverted {
                // Inverted sections render their body when the value is
                // falsey or missing.
                if value == nil || value?.isFalsey == true {
                    try renderNodes(body, context: context, partials: partials, depth: depth, delims: &delims, overrides: overrides, into: &out)
                }
                return
            }
            // Normal sections.
            switch value {
            case nil:
                break
            case .list(let items):
                for item in items {
                    try renderNodes(body, context: context.pushing(item), partials: partials, depth: depth, delims: &delims, overrides: overrides, into: &out)
                }
            case .dict:
                try renderNodes(body, context: context.pushing(value!), partials: partials, depth: depth, delims: &delims, overrides: overrides, into: &out)
            case .string, .number, .bool(true):
                // A scalar (or true) pushes itself so `{{.}}` works.
                try renderNodes(body, context: context.pushing(value!), partials: partials, depth: depth, delims: &delims, overrides: overrides, into: &out)
            case .null, .bool(false), .list([]):
                // Falsey: render nothing.
                break
            case .lambda(let f):
                // A lambda section: the lambda receives the raw body text.
                // Its output is re-parsed with the active delimiters and
                // rendered with the current context.
                let raw = f(bodyText)
                let reparsed = try parseWithDelims(raw, delims: delims)
                try renderNodes(reparsed, context: context, partials: partials, depth: depth, delims: &delims, overrides: overrides, into: &out)
            }

        case .partial(let name, let indent, _, _):
            try renderPartial(name, indent: indent, context: context, partials: partials, depth: depth, delims: &delims, into: &out)

        case .block(let name, let body, let bodyText, let indent, let standalone, _, _):
            // A block renders its own body (the default content) unless an
            // override with the same name is in scope. An override replaces
            // the block's body. When the block is standalone (its opening tag
            // sat on a line by itself), the line's leading whitespace was
            // consumed from the text, so the override is re-indented to the
            // expansion-site indent (the standalone indent, or the default
            // content's intrinsic indentation when the block is at column 0).
            // When the block is not standalone, the `before` whitespace is
            // already in the emitted text, so the override's continuation
            // lines are re-indented to the `before` whitespace.
            if let override = overrides[name] {
                // The expansion-site indent is the block's standalone indent
                // when it sat on a line by itself, otherwise the intrinsic
                // indentation of its default content (the indentation the
                // block's content carries in the parent). The override is
                // re-indented to that: its definition-site indent is removed
                // and the expansion-site indent is applied to every line.
                let target = standalone && !indent.isEmpty ? indent : intrinsicIndent(bodyText)
                // Reindent at the node level: render each override node
                // individually and reindent only TEXT nodes. BLOCK nodes
                // handle their own indentation, so their output is not
                // reindented by the outer block. First render the full
                // override to compute the definition-site indent.
                var fullRendered = ""
                try renderNodes(override, context: context, partials: partials, depth: depth, delims: &delims, overrides: overrides, into: &fullRendered)
                var full = fullRendered
                if full.hasPrefix("\n") { full = String(full.dropFirst()) }
                let def = definitionIndent(full.components(separatedBy: "\n"))
                var first = true
                for (idx, node) in override.enumerated() {
                    let isLastOverride = idx == override.count - 1
                    var rendered = ""
                    try render(node, isLast: isLastOverride, context: context, partials: partials, depth: depth, delims: &delims, overrides: overrides, into: &rendered)
                    switch node {
                    case .text:
                        // Reindent the text node: strip the definition-site
                        // indent and prepend the target indent. The leading
                        // newline is only dropped on the first node.
                        var s = rendered
                        if first {
                            if s.hasPrefix("\n") { s = String(s.dropFirst()) }
                        }
                        let hadTrailingNewline = s.hasSuffix("\n")
                        if hadTrailingNewline { s = String(s.dropLast()) }
                        let lines = s.components(separatedBy: "\n")
                        let stripped = lines.map { line -> String in
                            guard def > 0, line.count >= def else { return line }
                            let prefix = line.prefix(def)
                            guard prefix.allSatisfy({ $0 == " " || $0 == "\t" }) else { return line }
                            return String(line.dropFirst(def))
                        }
                        let result = stripped.map { target + $0 }.joined(separator: "\n")
                        let keepTrailing = hadTrailingNewline && (isLastOverride ? isLast : true)
                        out += (keepTrailing ? result + "\n" : result)
                    default:
                        // BLOCK and other nodes handle their own indentation.
                        out += rendered
                    }
                    first = false
                }
            } else {
                var rendered = ""
                try renderNodes(body, context: context, partials: partials, depth: depth, delims: &delims, overrides: overrides, into: &rendered)
                if standalone {
                    let target = indent.isEmpty ? intrinsicIndent(bodyText) : indent
                    out += deindent(rendered, indent: target)
                } else {
                    out += rendered
                }
            }

        case .parent(let name, let body, _, let indent, _, _):
            try renderParent(name, childBody: body, inherited: overrides, indent: indent, context: context, partials: partials, depth: depth, delims: &delims, into: &out)

        case .setDelimiters(let open, let close, _, _):
            // No output; the new delimiters are used for subsequent tags.
            delims = (open, close)
        }
    }

    /// Parses `text` with the given delimiters. Used to re-parse lambda
    /// output with the delimiters active at the lambda's position.
    private static func parseWithDelims(
        _ text: String,
        delims: (open: String, close: String)
    ) throws -> [Node] {
        try Parser().parse(text, open: delims.open, close: delims.close)
    }

    /// Resolves and renders a partial. A missing partial renders nothing.
    /// The partial inherits the current context and is re-indented by `indent`
    /// (the leading whitespace of its standalone line, if any). Recursion is
    /// bounded by `maxPartialDepth`.
    private static func renderPartial(
        _ name: String,
        indent: String,
        context: Context,
        partials: PartialResolver?,
        depth: Int,
        delims: inout (open: String, close: String),
        into out: inout String
    ) throws {
        guard let partials else { return }
        guard depth < maxPartialDepth else {
            throw MustacheError.recursionTooDeep(limit: maxPartialDepth)
        }
        guard let source = try partials.resolve(name) else { return }
        let reindented = reindent(source, indent: indent)
        let template = try Template.parse(reindented)
        try renderNodes(template.nodes, context: context, partials: partials, depth: depth + 1, delims: &delims, overrides: [:], into: &out)
    }

    /// Resolves and renders a parent (parametric partial). The parent's source
    /// is resolved through the same `PartialResolver` as `{{>name}}`, re-indented
    /// by the parent's own standalone indent, parsed, and rendered with the
    /// child's block overrides applied. Overrides thread down through nested
    /// parents; inherited (outer) overrides win over a nested parent's own.
    /// Recursion is bounded by `maxPartialDepth`.
    private static func renderParent(
        _ name: String,
        childBody: [Node],
        indent: String,
        context: Context,
        partials: PartialResolver?,
        depth: Int,
        delims: inout (open: String, close: String),
        into out: inout String
    ) throws {
        try renderParent(
            name,
            childBody: childBody,
            inherited: [:],
            indent: indent,
            context: context,
            partials: partials,
            depth: depth,
            delims: &delims,
            into: &out
        )
    }

    /// Renders a parent with an inherited override set (from an enclosing
    /// child). The effective override set merges the child's own blocks with
    /// the inherited set; on a name conflict the inherited override wins.
    private static func renderParent(
        _ name: String,
        childBody: [Node],
        inherited: [String: [Node]],
        indent: String,
        context: Context,
        partials: PartialResolver?,
        depth: Int,
        delims: inout (open: String, close: String),
        into out: inout String
    ) throws {
        guard let partials else { return }
        guard depth < maxPartialDepth else {
            throw MustacheError.recursionTooDeep(limit: maxPartialDepth)
        }
        guard let source = try partials.resolve(name) else { return }

        // The child's own block overrides (first same-named block wins).
        var own: [String: [Node]] = [:]
        for node in childBody {
            if case .block(let bname, let body, _, _, _, _, _) = node {
                if own[bname] == nil { own[bname] = body }
            }
        }
        // Effective set: own, with inherited overriding on conflict.
        var effective = own
        for (k, v) in inherited { effective[k] = v }

        let reindented = reindent(source, indent: indent)
        let template = try Template.parse(reindented)
        try renderNodes(template.nodes, context: context, partials: partials, depth: depth + 1, delims: &delims, overrides: effective, into: &out)
    }

    /// Prepends `indent` to the start of every line of `source`. Lines are
    /// split on `\n`. A trailing `\n` does not create a line to indent, so the
    /// empty component it produces is left empty (the newline is preserved).
    static func reindent(_ source: String, indent: String) -> String {
        guard !indent.isEmpty, !source.isEmpty else { return source }
        let hadTrailingNewline = source.hasSuffix("\n")
        var lines = source.components(separatedBy: "\n")
        if hadTrailingNewline {
            lines.removeLast()
        }
        let reindented = lines.map { indent + $0 }.joined(separator: "\n")
        return hadTrailingNewline ? reindented + "\n" : reindented
    }

    /// The intrinsic indentation of a block's default content: the leading
    /// whitespace of its first non-blank line (after dropping any leading
    /// newline). Used as the expansion-site indent when the block is not
    /// standalone.
    static func intrinsicIndent(_ bodyText: String) -> String {
        var s = bodyText
        if s.hasPrefix("\n") { s = String(s.dropFirst()) }
        for line in s.components(separatedBy: "\n") {
            if line.trimmingCharacters(in: .whitespaces).isEmpty { continue }
            let ws = line.prefix { $0 == " " || $0 == "\t" }
            return String(ws)
        }
        return ""
    }

    /// Re-indents an override body to a block's expansion-site indent: drops a
    /// leading newline, removes the definition-site indent from every line,
    /// then prepends the target indent to every line. `keepTrailingNewline`
    /// controls whether a trailing newline is preserved: it is kept for
    /// non-standalone blocks (the override's newline is the only one) and
    /// dropped for standalone blocks (the text after the block provides it).
    static func reindentOverride(_ source: String, indent: String, keepTrailingNewline: Bool) -> String {
        var s = source
        if s.hasPrefix("\n") { s = String(s.dropFirst()) }
        let hadTrailingNewline = s.hasSuffix("\n")
        if hadTrailingNewline { s = String(s.dropLast()) }
        let lines = s.components(separatedBy: "\n")
        let def = definitionIndent(lines)
        let stripped = lines.map { line -> String in
            guard def > 0, line.count >= def else { return line }
            let prefix = line.prefix(def)
            guard prefix.allSatisfy({ $0 == " " || $0 == "\t" }) else { return line }
            return String(line.dropFirst(def))
        }
        let result = stripped.map { indent + $0 }.joined(separator: "\n")
        return (hadTrailingNewline && keepTrailingNewline) ? result + "\n" : result
    }

    /// The definition-site indent of an override body: the leading whitespace
    /// of its first non-blank line.
    static func definitionIndent(_ lines: [String]) -> Int {
        for line in lines {
            if line.trimmingCharacters(in: .whitespaces).isEmpty { continue }
            return line.prefix { $0 == " " || $0 == "\t" }.count
        }
        return 0
    }

    /// Re-indents only the continuation lines (line 2+) of `source` to `indent`,
    /// leaving the first line untouched. Used for non-standalone blocks, where
    /// the first line is already placed after the `before` whitespace in the
    /// emitted text. A trailing `\\n` does not create a line to indent.
    static func reindentContinuation(_ source: String, indent: String) -> String {
        guard !indent.isEmpty else { return source }
        let hadTrailingNewline = source.hasSuffix("\n")
        let body = hadTrailingNewline ? String(source.dropLast()) : source
        let lines = body.components(separatedBy: "\n")
        guard lines.count > 1 else { return source }
        let first = lines[0]
        let rest = lines[1...].map { indent + $0 }.joined(separator: "\n")
        let result = first + "\n" + rest
        return hadTrailingNewline ? result + "\n" : result
    }

    /// Removes `indent` from the start of every line of `source`. Lines that
    /// do not start with `indent` are left unchanged. A trailing `\\n` does not
    /// create a line to de-indent.
    static func deindent(_ source: String, indent: String) -> String {
        guard !indent.isEmpty, !source.isEmpty else { return source }
        let hadTrailingNewline = source.hasSuffix("\n")
        var lines = source.components(separatedBy: "\n")
        if hadTrailingNewline { lines.removeLast() }
        let deindented = lines.map { line -> String in
            guard line.count >= indent.count else { return line }
            let prefix = line.prefix(indent.count)
            guard prefix.allSatisfy({ $0 == " " || $0 == "\t" }) else { return line }
            return String(line.dropFirst(indent.count))
        }
        let result = deindented.joined(separator: "\n")
        return hadTrailingNewline ? result + "\n" : result
    }

    /// HTML-escapes a string the way the spec expects.
    static func escape(_ s: String) -> String {
        var out = ""
        out.reserveCapacity(s.count)
        for ch in s {
            switch ch {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            case "\"": out += "&quot;"
            default: out.append(ch)
            }
        }
        return out
    }
}

extension Template {
    /// Parses `text` into a template that can be rendered many times.
    public static func parse(_ text: String) throws -> Template {
        try Parser().parse(text)
    }

    /// Renders this template against `data` (a `[String: Any]`, an
    /// `Encodable`-friendly value, or JSON).
    ///
    /// `partials` resolves `{{>name}}` tags; pass `nil` (the default) when
    /// the template has no partials.
    public func render(data: Any, partials: PartialResolver? = nil) throws -> String {
        let value = ValueBuilder.build(data)
        let context = Context(root: value)
        return try Renderer.render(nodes: nodes, context: context, partials: partials)
    }
}
