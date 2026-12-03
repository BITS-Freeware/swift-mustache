# Status

- **Current milestone:** M3 (core rendering).
- **Last done:** M2 values and context (2026-12-03): `Value` model (string, number, bool, null, list, dict, lambda) with `isFalsey` and `renderText`, `ValueBuilder` from `[String: Any]`/numbers/JSON, `Context` stack with dotted-name lookup and the implicit iterator `.`. `Value` is `Equatable` (lambdas compare equal). 37 unit tests cover construction, falsey, renderText, lookup, dotted names, stack search order and pushing.
- **Next step:** M3 core rendering: interpolation, sections, inverted sections, comments, set delimiters, standalone-line and indentation rules.
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-02: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-02: M0 — package, scripts/check.sh, CI (ubuntu+macos), vendored spec at upstream e8ec001, harness lists 194 expected failures; check green locally.
- 2026-12-02: M1 — Parser.swift (node tree + single-pass parse) and ParserTests (24 tests: every tag type, standalone rule, every error with line/column); check green locally.
- 2026-12-03: M2 — Value.swift (value model, isFalsey, renderText, ValueBuilder, Equatable), Context.swift (stack, dotted lookup, implicit iterator) and ValueTests (37 tests); check green locally.
