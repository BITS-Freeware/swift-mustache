# Roadmap

Goal: `swift-mustache` 0.1.0, a dependency-free Swift library (5.10+, macOS 13+, iOS 16+, Linux) that parses Mustache templates once and renders them many times, and passes every case of the official Mustache spec, the optional modules included.

Fixed choices: Swift Package Manager only; one library product, `Mustache`; no dependencies outside the Swift standard library and Foundation; MIT license; `scripts/check.sh` runs exactly what CI runs (`ubuntu-latest` and `macos-latest`, free on public repositories). Rendering never evaluates code from a template: lambdas are Swift closures that the caller supplies. HTML escaping is on by default.

Oracles:
- The Mustache spec (github.com/mustache/spec: the JSON files in `specs/`, including the optional `~lambdas`, `~inheritance` and `~dynamic-names` modules), vendored under `Tests/Conformance/spec/` with a `SOURCE.md` naming the upstream commit and license. The lambda cases name code in other languages; write each one's Swift equivalent once in the harness, keyed by test name.
- Round trips: for seeded random templates and data within the supported grammar, parsing then printing a template gives back the same text, and rendering is the same before and after.

## M0: Skeleton and CI
Package `Mustache`, `scripts/check.sh` (swift build, swift test), `.github/workflows/ci.yml` on `ubuntu-latest` and `macos-latest`, and the vendored spec with its `SOURCE.md`. A test harness that loads each spec file and runs its cases (cases expected to fail for now are listed, not skipped silently).
Done when: `scripts/check.sh` passes locally and on CI.

## M1: Parser
Parse a template into a tree: text, variables (`{{x}}`, `{{{x}}}`, `{{& x}}`), sections, inverted sections, comments, partials and set-delimiter tags, with dotted names and the implicit iterator `.`. Errors (an unclosed tag or section, a mismatched closing tag, a bad delimiter) carry line and column.
Done when: unit tests cover each tag type and each error.

## M2: Values and context
`Mustache.Value`: string, number, bool, null, list, dictionary, and a lambda. A context stack with dotted-name lookup as the spec defines it, and building values from `[String: Any]`, `Encodable` types and JSON.
Done when: unit tests cover lookup, dotted names and falsey values.

## M3: Core rendering
Interpolation, sections, inverted sections, comments, set delimiters, and standalone-line and indentation rules.
Done when: every case in `interpolation.json`, `sections.json`, `inverted.json`, `comments.json` and `delimiters.json` passes.

## M4: Partials
Partials from a caller-supplied loader (a dictionary, a folder, or a closure), with standalone indentation and recursion with a depth limit.
Done when: every case in `partials.json` passes.

## M5: Optional modules
Lambdas, template inheritance (blocks and parents) and dynamic names.
Done when: every case in `~lambdas.json`, `~inheritance.json` and `~dynamic-names.json` passes. Record the pass counts in `STATUS.md`.

## M6: Templates as values
`Template` is parsed once and is `Sendable`; rendering is thread-safe. A template cache keyed by name, and a printer that writes a parsed template back to text.
Done when: 1,000 seeded random templates round-trip through the printer, and a test renders one template from many tasks at once.

## M7: Performance
A benchmark (render a 200-row table template 10,000 times; record the time in `docs/PERF.md`) with a quick mode in `scripts/check.sh`.
Done when: the benchmark runs in `scripts/check.sh` and `docs/PERF.md` records the numbers.

## M8: Documentation and 0.1.0
README API guide with examples verified against the real API, `CHANGELOG.md`, and tag `v0.1.0`.
Done when: the tag is pushed with CI green. Then list "Move to BITS-Freeware" under Needs the Maintainer.
