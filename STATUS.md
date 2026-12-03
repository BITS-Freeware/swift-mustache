# Status

- **Current milestone:** M5 (optional modules: lambdas, inheritance, dynamic names).
- **Last done:** M4 partials (2026-12-03): `PartialResolver` (dictionary/folder/closure), standalone indentation (reindent, trailing-newline safe), recursion with a depth limit (100). All 12 `partials.json` cases pass; conformance 134/194 (the 60 remaining are M5 optional modules, listed as expected failures).
- **Next step:** M5 lambdas first: a lambda value that receives the raw section text and returns rendered output; then inheritance (blocks/parents) and dynamic names.
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-02: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-02: M0 — package, scripts/check.sh, CI (ubuntu+macos), vendored spec at upstream e8ec001, harness lists 194 expected failures; check green locally.
- 2026-12-02: M1 — Parser.swift (node tree + single-pass parse) and ParserTests (24 tests: every tag type, standalone rule, every error with line/column); check green locally.
- 2026-12-03: M2 — Value.swift (value model, isFalsey, renderText, ValueBuilder, Equatable), Context.swift (stack, dotted lookup, implicit iterator) and ValueTests (37 tests); check green locally.
- 2026-12-03: M3 — Renderer.swift (interpolation, sections, inverted sections, comments, set delimiters) and the standalone-line rule for LF/CRLF/CR; all 5 core spec files pass, conformance 122/194; check green locally.
- 2026-12-03: M4 — Partials.swift (PartialResolver: dictionary/folder/closure) and partial rendering in Render.swift (standalone indentation via reindent, recursion depth limit 100); all 12 partials.json cases pass, conformance 134/194; check green locally.
- 2026-12-03: fixed Linux CI build — `kCFBooleanTrue`/`kCFBooleanFalse` and `CFGetTypeID` are not exposed to Swift on Linux; detect a CFBoolean NSNumber by its char `objCType` ("c"/"C"), which JSON booleans and Swift `Bool` bridge to while JSON integers bridge to "q". CI green on ubuntu-latest + macos-latest.
