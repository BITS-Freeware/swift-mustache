# Status

- **Current milestone:** M5 (optional modules: lambdas, inheritance, dynamic names).
- **Last done:** M5 inheritance (2026-12-04): `{{<name}}` parents and `{{$block}}...{{/block}}` blocks (ADR 0006). Override reindent is done at the node level — each override node is rendered individually and only TEXT nodes are reindented, so nested blocks keep their own expansion-site indent. All 14 `~inheritance.json` cases pass. Also promoted the 2 delimiters cases that use partials (deferred to M4) to expected-passing. Conformance 173/194 (the 21 remaining are all dynamic-names, listed as expected failures).
- **Next step:** M5 dynamic names: `{{>*name}}` / `{{>**name}}` (dynamic partials and names).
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
- 2026-12-04: M5 inheritance — `{{<name}}` parents + `{{$block}}` blocks (ADR 0006); node-level override reindent so nested blocks keep their own indent; all 14 `~inheritance.json` cases pass; promoted the 2 partial-using delimiters cases to expected-passing; conformance 173/194 (21 dynamic-names remain).
