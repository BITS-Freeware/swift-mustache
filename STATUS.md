# Status

- **Current milestone:** M7 (performance: benchmark + quick mode in check.sh).
- **Last done:** M6 templates as values (2026-12-04): `Template`/`Node` are `Sendable`; `Printer` writes a parsed template back to text (stateful — tracks active delimiters, so set-delimiter tags and the tags after them round-trip exactly); `TemplateCache` is a thread-safe name-keyed cache (NSLock, parse-once). 1,000 seeded random templates round-trip exactly and a test renders one template from 64 concurrent tasks. Conformance 194/194; 71 tests pass. M6 complete.
- **Next step:** M7 — a benchmark (render a 200-row table template 10,000 times; record the time in `docs/PERF.md`) with a quick mode in `scripts/check.sh`.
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
- 2026-12-04: M6 templates as values — `Template`/`Node` marked `Sendable`; `Printer` (stateful, tracks active delimiters) writes a parsed template back to text so the lossless grammar round-trips exactly (`print(parse(s)) == s`, incl. set-delimiter tags); `TemplateCache` (NSLock, parse-once, resolver-backed) is thread-safe; 1,000 seeded random templates round-trip and a test renders one template from 64 concurrent tasks; conformance 194/194; 71 tests pass; M6 complete.
