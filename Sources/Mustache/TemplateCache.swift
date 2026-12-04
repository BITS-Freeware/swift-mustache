import Foundation

/// A thread-safe cache of parsed templates, keyed by name.
///
/// A template is parsed at most once: the first `template(named:)` call
/// resolves the source, parses it and stores the result; later calls return
/// the same parsed `Template` without re-parsing. Because `Template` is
/// `Sendable` and immutable, the cached value can be handed to any task and
/// rendered concurrently.
///
/// Sources come from a resolver (the same shape as a `PartialResolver`), so
/// the cache stays dependency-free. Use `register(_:named:)` to add a source
/// directly instead of (or in addition to) a resolver.
public final class TemplateCache: @unchecked Sendable {
    private let lock = NSLock()
    private var cache: [String: Template] = [:]
    private let resolve: (String) throws -> String?

    /// Creates an empty cache. `resolve` maps a name to its source text, or
    /// `nil` when the name is unknown.
    public init(resolve: @escaping (String) throws -> String? = { _ in nil }) {
        self.resolve = resolve
    }

    /// Creates a cache backed by a `PartialResolver`.
    public init(resolver: PartialResolver) {
        self.resolve = { try resolver.resolve($0) }
    }

    /// Registers `source` under `name`, parsing it now and storing the result.
    /// Re-registering a name replaces the cached template.
    @discardableResult
    public func register(_ source: String, named name: String) throws -> Template {
        let template = try Template.parse(source)
        lock.lock()
        cache[name] = template
        lock.unlock()
        return template
    }

    /// Returns the parsed template for `name`, parsing and caching it on the
    /// first call. Throws `MustacheError.parse` if the source is malformed,
    /// or `MustacheError.notImplemented` if the name cannot be resolved.
    public func template(named name: String) throws -> Template {
        lock.lock()
        if let cached = cache[name] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let source: String
        do {
            guard let resolved = try resolve(name) else {
                throw MustacheError.notImplemented("no template named \(name)")
            }
            source = resolved
        } catch {
            throw error
        }

        let template = try Template.parse(source)
        lock.lock()
        // A concurrent call may have filled the slot first; last write wins,
        // and both parses are equivalent, so this is safe.
        cache[name] = template
        lock.unlock()
        return template
    }

    /// The number of templates currently cached.
    public var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return cache.count
    }
}
