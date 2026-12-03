import Foundation

/// A Mustache value: anything a template can look up or render.
///
/// Values are built from `[String: Any]`, `Encodable` types or JSON. The
/// `lambda` case is used by the optional `~lambdas` module.
public enum Value {
    case string(String)
    case number(Double)
    case bool(Bool)
    case null
    case list([Value])
    case dict([String: Value])
    case lambda((String) -> String)

    /// True when this value is "falsey" per the spec: null, false, or an
    /// empty list. Falsey values make a section render nothing and an
    /// inverted section render its body.
    public var isFalsey: Bool {
        switch self {
        case .null, .bool(false):
            return true
        case .list(let l):
            return l.isEmpty
        default:
            return false
        }
    }

    /// The string form used when rendering an unescaped value.
    var renderText: String {
        switch self {
        case .string(let s): return s
        case .number(let d): return Value.formatNumber(d)
        case .bool(let b): return b ? "true" : "false"
        case .null: return ""
        case .list, .dict: return ""
        case .lambda: return ""
        }
    }

    /// Formats a number the way the spec expects: integers without a
    /// fractional part, decimals with their shortest round-trip form.
    static func formatNumber(_ d: Double) -> String {
        if d == d.rounded() && abs(d) < 1e15 {
            return String(Int64(d))
        }
        return String(d)
    }
}

extension Value: Equatable {
    /// Structural equality. Lambdas are opaque closures, so two lambdas are
    /// always considered equal; this is fine for tests and for any equality
    /// the library needs (the conformance harness compares rendered text).
    public static func == (lhs: Value, rhs: Value) -> Bool {
        switch (lhs, rhs) {
        case (.string(let a), .string(let b)): return a == b
        case (.number(let a), .number(let b)): return a == b
        case (.bool(let a), .bool(let b)): return a == b
        case (.null, .null): return true
        case (.list(let a), .list(let b)): return a == b
        case (.dict(let a), .dict(let b)): return a == b
        case (.lambda, .lambda): return true
        default: return false
        }
    }
}

/// Builds a `Value` from an arbitrary Swift value.
public enum ValueBuilder {
    /// Builds a value from `any`.
    ///
    /// - `String` → `.string`
    /// - `Int`, `Int32`, `Int64`, `UInt*`, `Double`, `Float` → `.number`
    /// - `Bool` → `.bool`
    /// - `NSNull` / `nil` → `.null`
    /// - `[Any]` → `.list`
    /// - `[String: Any]` → `.dict`
    /// - anything else → its `String(describing:)` as `.string`
    public static func build(_ any: Any) -> Value {
        if let s = any as? String { return .string(s) }
        // Numbers and booleans. A Swift Bool and a JSON boolean both bridge
        // to a CFBoolean NSNumber whose objCType is "c" (signed char), while
        // a JSON integer bridges to a wider type ("q" on macOS, "q"/"l" on
        // Linux). `as? Bool` alone is unreliable — it also succeeds for 0/1
        // integer NSNumbers on macOS — so detect the CFBoolean by its char
        // objCType. This is portable: the `kCFBooleanTrue`/`kCFBooleanFalse`
        // globals and `CFGetTypeID` are not exposed to Swift on Linux.
        if let n = any as? NSNumber {
            let type = String(cString: n.objCType)
            if type == "c" || type == "C" {
                return .bool(n.boolValue)
            }
            let isInt = type == "i" || type == "s" || type == "l"
                || type == "q" || type == "I" || type == "S" || type == "L"
                || type == "Q"
            return .number(isInt ? Double(n.intValue) : n.doubleValue)
        }
        // Non-NSNumber booleans (e.g. a Swift Bool on Linux).
        if let b = any as? Bool { return .bool(b) }
        // Swift integer types (reliable on Linux and macOS).
        if let i = any as? Int { return .number(Double(i)) }
        if let i = any as? Int32 { return .number(Double(i)) }
        if let i = any as? Int64 { return .number(Double(i)) }
        if let i = any as? Int16 { return .number(Double(i)) }
        if let i = any as? Int8 { return .number(Double(i)) }
        if let i = any as? UInt { return .number(Double(i)) }
        if let i = any as? UInt32 { return .number(Double(i)) }
        if let i = any as? UInt64 { return .number(Double(i)) }
        if let i = any as? UInt16 { return .number(Double(i)) }
        if let i = any as? UInt8 { return .number(Double(i)) }
        if let d = any as? Double { return .number(d) }
        if let f = any as? Float { return .number(Double(f)) }
        if let l = any as? (String) -> String { return .lambda(l) }
        if (any as? NSNull) != nil { return .null }
        if let arr = any as? [Any] { return .list(arr.map { build($0) }) }
        if let dict = any as? [String: Any] {
            return .dict(dict.mapValues { build($0) })
        }
        return .string(String(describing: any))
    }
}
