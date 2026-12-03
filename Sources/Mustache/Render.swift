import Foundation

/// Renders a parsed template tree against a context.
///
/// The parser already applied the standalone-line rule and set-delimiter
/// changes, so the renderer only walks the node tree, looks up values and
/// emits text. HTML escaping is on for `{{name}}` and off for `{{{name}}}`
/// and `{{&name}}`.
enum Renderer {
    /// Renders `nodes` against `context`, returning the output text.
    static func render(nodes: [Node], context: Context) throws -> String {
        var out = ""
        try renderNodes(nodes, context: context, into: &out)
        return out
    }

    private static func renderNodes(_ nodes: [Node], context: Context, into out: inout String) throws {
        for node in nodes {
            try render(node, into: &out, context: context)
        }
    }

    private static func render(_ node: Node, into out: inout String, context: Context) throws {
        switch node {
        case .text(let s):
            out += s

        case .variable(let name, let escaped, _, _):
            guard let value = context.lookup(name) else { return }
            switch value {
            case .lambda(let f):
                // Lambdas are always unescaped; the raw section text is
                // supplied in M5. For M3 the core spec has no lambdas.
                out += f("")
            default:
                let text = value.renderText
                out += escaped ? escape(text) : text
            }

        case .section(let name, let inverted, let body, _, _):
            let value = context.lookup(name)
            if inverted {
                // Inverted sections render their body when the value is
                // falsey or missing.
                if value == nil || value?.isFalsey == true {
                    try renderNodes(body, context: context, into: &out)
                }
                return
            }
            // Normal sections.
            switch value {
            case nil:
                break
            case .list(let items):
                for item in items {
                    try renderNodes(body, context: context.pushing(item), into: &out)
                }
            case .dict:
                try renderNodes(body, context: context.pushing(value!), into: &out)
            case .string, .number, .bool(true):
                // A scalar (or true) pushes itself so `{{.}}` works.
                try renderNodes(body, context: context.pushing(value!), into: &out)
            case .null, .bool(false), .list([]):
                // Falsey: render nothing.
                break
            case .lambda:
                // A lambda section renders the lambda's output (M5).
                break
            }

        case .partial(let name, _, _):
            throw MustacheError.notImplemented("partials (M4)")
        }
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
    public func render(data: Any) throws -> String {
        let value = ValueBuilder.build(data)
        let context = Context(root: value)
        return try Renderer.render(nodes: nodes, context: context)
    }
}
