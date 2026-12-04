/// A parsed Mustache template: a tree of nodes.
///
/// Parsing is done once (`Template.init`); the tree is immutable and can be
/// rendered any number of times.
public enum Node: Equatable, Sendable {
    /// Literal text, exactly as written in the template.
    case text(String)
    /// `{{name}}` (escaped) or `{{{name}}}` / `{{&name}}` (unescaped).
    case variable(name: String, escaped: Bool, line: Int, column: Int)
    /// `{{#name}} ... {{/name}}`, or inverted `{{^name}} ... {{/name}}`.
    /// `bodyText` is the raw text between the section tags, passed to a
    /// lambda when the section name resolves to one.
    case section(
        name: String,
        inverted: Bool,
        body: [Node],
        bodyText: String,
        line: Int,
        column: Int
    )
    /// `{{>name}}` (or `{{<name}}`, the same thing). `indent` is the leading
    /// whitespace of the partial's line when it is standalone; the renderer
    /// prepends it to every line of the partial's source before rendering.
    case partial(name: String, indent: String, line: Int, column: Int)
    /// `{{>*name}}` (dynamic-names module). `name` is a dotted name resolved
    /// once against the context at render time; the resulting string is the
    /// partial name. `indent` is the leading whitespace of the tag's line when
    /// it is standalone, used to re-indent the resolved partial's source.
    case dynamicPartial(name: String, indent: String, line: Int, column: Int)
    /// `{{=<open> <close>=}}` — sets the delimiters for all subsequent tags.
    /// The renderer emits nothing for this node; it only changes the
    /// delimiters used when re-parsing lambda output.
    case setDelimiters(open: String, close: String, line: Int, column: Int)
    /// A block `{{$name}} ... {{/name}}` (inheritance module). `indent` is the
    /// leading whitespace of the block's standalone line, used to re-indent an
    /// override that replaces this block. `standalone` is true when the whole
    /// `{{$name}}...{{/name}}` construct sits on a line by itself; only then is
    /// an override re-indented (otherwise the `before` whitespace is already in
    /// the emitted text and the override is inserted as-is). `bodyText` is the
    /// raw body (minus the closing tag).
    case block(
        name: String,
        body: [Node],
        bodyText: String,
        indent: String,
        standalone: Bool,
        line: Int,
        column: Int
    )
    /// A parent `{{<name}} ... {{/name}}` (inheritance module): a parametric
    /// partial. `indent` is the leading whitespace of the parent's standalone
    /// line. `body` holds the child's blocks (the overrides).
    case parent(
        name: String,
        body: [Node],
        bodyText: String,
        indent: String,
        line: Int,
        column: Int
    )
    /// Lambdas are not a node: `{{&name}}` whose value is a lambda renders
    /// the lambda's output (M5), so no dedicated case is needed.
}

/// A parsed template.
public struct Template: Equatable, Sendable {
    public let nodes: [Node]

    init(nodes: [Node]) {
        self.nodes = nodes
    }
}
