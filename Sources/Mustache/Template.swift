/// A parsed Mustache template: a tree of nodes.
///
/// Parsing is done once (`Template.init`); the tree is immutable and can be
/// rendered any number of times.
public enum Node: Equatable {
    /// Literal text, exactly as written in the template.
    case text(String)
    /// `{{name}}` (escaped) or `{{{name}}}` / `{{&name}}` (unescaped).
    case variable(name: String, escaped: Bool, line: Int, column: Int)
    /// `{{#name}} ... {{/name}}`, or inverted `{{^name}} ... {{/name}}`.
    case section(name: String, inverted: Bool, body: [Node], line: Int, column: Int)
    /// `{{>name}}` (or `{{<name}}`, the same thing). `indent` is the leading
    /// whitespace of the partial's line when it is standalone; the renderer
    /// prepends it to every line of the partial's source before rendering.
    case partial(name: String, indent: String, line: Int, column: Int)
    /// Lambdas are not a node: `{{&name}}` whose value is a lambda renders
    /// the lambda's output (M5), so no dedicated case is needed.
}

/// A parsed template.
public struct Template: Equatable {
    public let nodes: [Node]

    init(nodes: [Node]) {
        self.nodes = nodes
    }
}
