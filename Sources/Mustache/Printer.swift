import Foundation

/// Writes a parsed template back to text.
///
/// The printer is the inverse of the parser for the **lossless grammar**:
/// canonical tags (no extra whitespace inside the delimiters), no comments,
/// and no standalone tags. For templates in that grammar,
/// `print(parse(s)) == s` exactly, which in turn makes rendering identical
/// before and after a round trip (the same text renders the same).
///
/// The printer tracks the active delimiters as it walks the tree, so
/// set-delimiter tags and the tags that follow them are emitted with the
/// delimiters that were in force when they were written. The parser drops
/// comments and consumes the line endings of standalone tags, so those two
/// cannot be reproduced; everything else is.
public struct Printer: Sendable {
    public init() {}

    /// Writes `template` back to text.
    public func print(_ template: Template) -> String {
        var out = ""
        var open = "{{"
        var close = "}}"
        for node in template.nodes {
            print(node, into: &out, open: &open, close: &close)
        }
        return out
    }

    private func print(_ node: Node, into out: inout String,
                       open: inout String, close: inout String) {
        switch node {
        case .text(let s):
            out += s
        case .variable(let name, let escaped, _, _):
            if escaped {
                out += open + name + close
            } else {
                // Triple-stash / unescaped: open + "{" + name + "}" + close.
                out += open + "{" + name + "}" + close
            }
        case .section(let name, let inverted, let body, _, _, _):
            out += open + (inverted ? "^" : "#") + name + close
            for child in body { print(child, into: &out, open: &open, close: &close) }
            out += open + "/" + name + close
        case .partial(let name, _, _, _):
            out += open + ">" + name + close
        case .dynamicPartial(let name, _, _, _):
            out += open + ">*" + name + close
        case .setDelimiters(let newOpen, let newClose, _, _):
            // Written with the delimiters in force before the change.
            out += open + "= " + newOpen + " " + newClose + "=" + close
            open = newOpen
            close = newClose
        case .block(let name, let body, _, _, _, _, _):
            out += open + "$" + name + close
            for child in body { print(child, into: &out, open: &open, close: &close) }
            out += open + "/" + name + close
        case .parent(let name, let body, _, _, _, _):
            out += open + "<" + name + close
            for child in body { print(child, into: &out, open: &open, close: &close) }
            out += open + "/" + name + close
        }
    }
}

extension Template {
    /// Writes this template back to text (see `Printer`).
    public func printed() -> String {
        Printer().print(self)
    }
}
