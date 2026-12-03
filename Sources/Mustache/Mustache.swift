/// swift-mustache: logic-less Mustache templates for Swift.
///
/// The public API is built up milestone by milestone (see ROADMAP.md).
/// As of M0 the library exposes only its error type; the template API
/// lands with the parser (M1) and rendering (M3).
public enum MustacheError: Error, CustomStringConvertible, Equatable {
    /// The feature has not been implemented yet.
    case notImplemented(String)
    /// A template or tag is malformed. `position` is 1-based line and column.
    case parse(String, line: Int, column: Int)
    /// A partial recursed deeper than the allowed limit.
    case recursionTooDeep(limit: Int)

    public var description: String {
        switch self {
        case .notImplemented(let what):
            return "not implemented yet: \(what)"
        case .parse(let message, let line, let column):
            return "parse error at line \(line), column \(column): \(message)"
        case .recursionTooDeep(let limit):
            return "partial recursion exceeded the depth limit of \(limit)"
        }
    }
}
