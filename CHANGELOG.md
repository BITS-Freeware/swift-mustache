# Changelog

All notable changes to this project are listed here.

## 0.1.0 (2026-12-04)

First release.

### Added

- Logic-less Mustache rendering held to the official Mustache spec (194/194 conformance cases).
- Interpolation with HTML escaping (`{{name}}`) and unescaped (`{{{name}}}`, `{{&name}}`).
- Sections (`{{#name}}`), inverted sections (`{{^name}}`), and comments (`{{! }}`).
- Set delimiters (`{{=<% %>=}}`).
- Partials (`{{>name}}`) with dictionary, folder, and closure resolvers.
- Dynamic partials (`{{>*name}}`).
- Inheritance: parametric partials (`{{<parent}}`) and blocks (`{{$name}}`).
- Lambdas: a `(String) -> String` value called with a section's text.
- `Template.parse` / `Template.render(data:partials:)`; `Template` and `Node` are `Sendable`.
- `Printer`: writes a parsed template back to text (lossless round-trip).
- `TemplateCache`: thread-safe, parse-once, name-keyed template cache.
- `ValueBuilder`: converts `String`, numbers, `Bool`, `nil`, lists, dictionaries, and closures into values.
- `scripts/check.sh` (full and `--quick` modes) and `scripts/bench.sh` (performance benchmark).

### Performance

A 200-row table template renders in roughly 270 microseconds per render in a release build on Apple silicon. See `docs/PERF.md`.
