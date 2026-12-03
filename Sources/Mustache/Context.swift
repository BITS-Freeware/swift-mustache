import Foundation

/// A Mustache context: a stack of values, with the most recently pushed
/// value on top.
///
/// Names are resolved against the stack as the spec defines: the first
/// segment of a (possibly dotted) name is searched from the top of the
/// stack down, and each further segment is resolved against the value found
/// by the previous one. The implicit iterator `.` is the value on top of
/// the stack.
public struct Context {
    /// The context stack, top last.
    private(set) var stack: [Value]

    /// Creates a context with a single root value.
    public init(root: Value) {
        self.stack = [root]
    }

    /// A copy of this context with `value` pushed on top.
    public func pushing(_ value: Value) -> Context {
        var c = self
        c.stack.append(value)
        return c
    }

    /// The value on top of the stack (the implicit iterator).
    public var current: Value? { stack.last }

    /// Resolves `name` against the stack.
    ///
    /// - For `.`: the value on top of the stack.
    /// - For a dotted name: the first segment is searched from the top of
    ///   the stack down (only dictionary contexts are searched); each
    ///   further segment is resolved against the value found by the
    ///   previous one. If any step fails, the name resolves to `nil`.
    public func lookup(_ name: String) -> Value? {
        if name == "." {
            return stack.last
        }
        let segments = name.split(separator: ".").map(String.init)
        guard let first = segments.first else { return nil }

        // Find the first segment, searching from the top of the stack.
        var current: Value?
        for ctx in stack.reversed() {
            if case .dict(let d) = ctx, let v = d[first] {
                current = v
                break
            }
        }
        guard var cur = current else { return nil }

        for seg in segments.dropFirst() {
            if case .dict(let d) = cur, let v = d[seg] {
                cur = v
            } else {
                return nil
            }
        }
        return cur
    }
}
