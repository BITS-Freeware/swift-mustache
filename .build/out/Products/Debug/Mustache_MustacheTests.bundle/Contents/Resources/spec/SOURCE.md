# Vendored spec

The `*.json` files in this directory are the official Mustache spec test
cases, vendored from <https://github.com/mustache/spec>.

- Upstream commit: `e8ec001db7f594521e773c34866aca2b5d6b0037`
- Vendored on: 2026-12-02
- License: MIT (Copyright (c) 2010-2022 Mustache Contributors), as stated in
  the upstream `LICENSE` file.

Files are copied verbatim from the upstream `specs/` directory. They are
generated from the upstream YAML files; do not edit them here. To update,
re-copy from a fresh clone at a newer commit and record the new commit above.

The `~`-prefixed files are the optional modules: lambdas, inheritance and
dynamic names. The lambda cases name code in other languages; their Swift
equivalents are written once in the test harness, keyed by test name
(`Tests/MustacheTests/ConformanceTests.swift`).
