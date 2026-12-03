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
        try renderNodes(nodes, context: context, partials: partials, depth: depth, delims: &delims, into: &out)
        return out
    }

    private static func renderNodes(
        _ nodes: [Node],
        context: Context,
        partials: PartialResolver?,
        depth: Int,
        delims: inout (open: String, close: String),
        into out: inout String
    ) throws {
        for node in nodes {
            try render(node, context: context, partials: partials, depth: depth, delims: &delims, into: &out)
        }
    }

    private static func render(
        _ node: Node,
        context: Context,
        partials: PartialResolver?,
        depth: Int,
        delims: inout (open: String, close: String),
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
                try renderNodes(reparsed, context: context, partials: partials, depth: depth, delims: &delims, into: &rendered)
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
                    try renderNodes(body, context: context, partials: partials, depth: depth, delims: &delims, into: &out)
                }
                return
            }
            // Normal sections.
            switch value {
            case nil:
                break
            case .list(let items):
                for item in items {
                    try renderNodes(body, context: context.pushing(item), partials: partials, depth: depth, delims: &delims, into: &out)
                }
            case .dict:
                try renderNodes(body, context: context.pushing(value!), partials: partials, depth: depth, delims: &delims, into: &out)
            case .string, .number, .bool(true):
                // A scalar (or true) pushes itself so `{{.}}` works.
                try renderNodes(body, context: context.pushing(value!), partials: partials, depth: depth, delims: &delims, into: &out)
            case .null, .bool(false), .list([]):
                // Falsey: render nothing.
                break
            case .lambda(let f):
                // A lambda section: the lambda receives the raw body text.
                // Its output is re-parsed with the active delimiters and
                // rendered with the current context.
                let raw = f(bodyText)
                let reparsed = try parseWithDelims(raw, delims: delims)
                try renderNodes(reparsed, context: context, partials: partials, depth: depth, delims: &delims, into: &out)
            }

        case .partial(let name, let indent, _, _):
            try renderPartial(name, indent: indent, context: context, partials: partials, depth: depth, delims: &delims, into: &out)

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
        try renderNodes(template.nodes, context: context, partials: partials, depth: depth + 1, delims: &delims, into: &out)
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
