# Status

- **Current milestone:** M6 (templates as values: Sendable, thread-safe, cache, printer).
- **Last done:** M5 dynamic names (2026-12-04): `{{>*name}}` dynamic partials (ADR 0007). Parser detects `*` prefix in `>` tags and emits a `dynamicPartial` node; renderer resolves the dotted name once via `context.lookup` and renders the resulting partial. No double-dereferencing or composed dereferencing (both spec cases pass by natural lookup failure). All 21 `~dynamic-names.json` cases pass. Conformance 194/194. M5 complete.
- **Next step:** M6 — `Template` is `Sendable`; rendering is thread-safe; a template cache keyed by name; a printer that writes a parsed template back to text.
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
- 2026-12-04: M5 dynamic names — `{{>*name}}` dynamic partials (ADR 0007); parser strips one leading `*` and emits a `dynamicPartial` node; renderer resolves the dotted name once and renders the resulting partial; no double/composed dereferencing (both spec cases pass by natural lookup failure); all 21 `~dynamic-names.json` cases pass; conformance 194/194; M5 complete.
