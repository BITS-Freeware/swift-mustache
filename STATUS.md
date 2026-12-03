# Status

- **Current milestone:** M4 (partials).
- **Last done:** M3 core rendering (2026-12-03): interpolation, sections, inverted sections, comments, set delimiters, and the standalone-line rule (LF, CRLF and CR line endings). All 5 core spec files pass; conformance 122/194 (the 72 remaining are M4 partials and M5 optional modules, listed as expected failures).
- **Next step:** M4 partials: a caller-supplied loader (dictionary/folder/closure), standalone indentation, recursion with a depth limit.
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-02: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-02: M0 — package, scripts/check.sh, CI (ubuntu+macos), vendored spec at upstream e8ec001, harness lists 194 expected failures; check green locally.
- 2026-12-02: M1 — Parser.swift (node tree + single-pass parse) and ParserTests (24 tests: every tag type, standalone rule, every error with line/column); check green locally.
- 2026-12-03: M2 — Value.swift (value model, isFalsey, renderText, ValueBuilder, Equatable), Context.swift (stack, dotted lookup, implicit iterator) and ValueTests (37 tests); check green locally.
- 2026-12-03: M3 — Renderer.swift (interpolation, sections, inverted sections, comments, set delimiters) and the standalone-line rule for LF/CRLF/CR; all 5 core spec files pass, conformance 122/194; check green locally.
