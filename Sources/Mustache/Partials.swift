import Foundation

/// Resolves partial names to their source text.
///
/// A caller supplies a resolver so the library stays dependency-free and
/// testable. The three built-in resolvers cover the common cases:
///
/// - `PartialResolver.dictionary` — a fixed `[String: String]` map.
/// - `PartialResolver.folder` — reads `name` (or `name.mustache`) from a
///   directory on disk.
/// - `PartialResolver.closure` — any `(String) throws -> String?` function.
///
/// `resolve` returns the partial's source text, or `nil` when the partial
/// is not found (the spec renders a missing partial as nothing).
public struct PartialResolver {
    private let _resolve: (String) throws -> String?

    public init(_ resolve: @escaping (String) throws -> String?) {
        self._resolve = resolve
    }

    /// Resolves `name` to its source text, or `nil` if it is not found.
    public func resolve(_ name: String) throws -> String? {
        try _resolve(name)
    }

    /// A resolver backed by a fixed dictionary of partial sources.
    public static func dictionary(_ partials: [String: String]) -> PartialResolver {
        PartialResolver { partials[$0] }
    }

    /// A resolver that reads partials from a folder on disk.
    ///
    /// For a name `foo` it tries `foo`, `foo.mustache` and `foo.html` in
    /// `folder`. A missing file resolves to `nil`.
    public static func folder(_ folder: String) -> PartialResolver {
        PartialResolver { name in
            let fm = FileManager.default
            let base = folder.hasSuffix("/") ? folder : folder + "/"
            for candidate in [name, "\(name).mustache", "\(name).html"] {
                let path = base + candidate
                if fm.fileExists(atPath: path) {
                    return try String(contentsOfFile: path, encoding: .utf8)
                }
            }
            return nil
        }
    }
}
