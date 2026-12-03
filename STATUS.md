# Status

- **Current milestone:** M2 (values and context).
- **Last done:** M1 parser (2026-12-02): single-pass parser producing a node tree (text, variables escaped/unescaped, sections, inverted sections, comments, partials, set-delimiters), dotted names, implicit iterator `.`, standalone-line rule, and parse errors with 1-based line/column. 24 unit tests cover each tag type and each error.
- **Next step:** M2 values and context: a value model (string, number, bool, list, map, lambda) and context stack with dotted-name lookup.
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-02: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-02: M0 — package, scripts/check.sh, CI (ubuntu+macos), vendored spec at upstream e8ec001, harness lists 194 expected failures; check green locally.
- 2026-12-02: M1 — Parser.swift (node tree + single-pass parse) and ParserTests (24 tests: every tag type, standalone rule, every error with line/column); check green locally.
