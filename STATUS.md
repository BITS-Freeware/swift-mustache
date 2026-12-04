# Status

- **Current milestone:** none — all milestones (M0–M8) complete.
- **Last done:** M8 (2026-12-04): README API guide with examples verified by `ReadmeExampleTests` (11 tests, kept as a permanent guard); `CHANGELOG.md` for 0.1.0; 82 tests pass; CI green; tag `v0.1.0` pushed. swift-mustache is done.
- **Next step:** nothing to build. Awaiting "Move to BITS-Freeware" (Needs the Maintainer).
- **Blocked on:** nothing.

## Needs the Maintainer

- Move to BITS-Freeware: the library is complete at `v0.1.0` (2026-12-04); Mahler decides when and how to move the repository.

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
- 2026-12-04: M7 performance — `Bench` executable (200-row table template, 10,000 renders, release build, parse once, 100 warm-up); `scripts/bench.sh` records the numbers in `docs/PERF.md`; `scripts/check.sh` runs the benchmark in full mode and skips it with `--quick`; release: parse 41 us, render avg 266 us; 71 tests pass; M7 complete.
- 2026-12-04: M8 docs — README API guide (install, quick start, data, interpolation, sections, inverted sections, comments, partials, dynamic partials, inheritance, lambdas, set delimiters, reuse, cache, performance); every example verified by `ReadmeExampleTests` (11 tests, kept as a guard); `CHANGELOG.md` for 0.1.0; 82 tests pass.
- 2026-12-04: M8 release — CI green on the docs commit; annotated tag `v0.1.0` pushed; "Move to BITS-Freeware" listed under Needs the Maintainer; all milestones (M0–M8) complete.
