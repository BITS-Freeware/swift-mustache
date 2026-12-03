# 0001 — Vendor the official Mustache spec as the conformance oracle

## Context

The roadmap fixes the official Mustache spec (github.com/mustache/spec) as
the conformance oracle, including the optional `~lambdas`, `~inheritance`
and `~dynamic-names` modules. Fetching the spec at test time would make the
test suite depend on the network and on upstream staying up; the repository
must also be able to show exactly which spec revision it is held to.

## Decision

Copy the upstream `specs/*.json` files verbatim into
`Tests/Conformance/spec/`, with a `SOURCE.md` naming the upstream commit
(`e8ec001db7f594521e773c34866aca2b5d6b0037`, vendored 2026-12-02) and its
license (MIT, Copyright (c) 2010-2022 Mustache Contributors). The files are
generated from upstream YAML and are never edited here; an update is a
re-copy from a fresh clone plus a `SOURCE.md` commit bump, said in the
commit message.

The test harness (`Tests/MustacheTests/ConformanceTests.swift`) loads every
spec file from the test bundle and runs every case. Cases expected to pass
are listed in `expectedPassing` (file → set of case names, `"*"` for all);
every other case is printed as an expected failure and not asserted, so the
suite stays green while the library is built up milestone by milestone.
Nothing is skipped silently: the expected-failure list is printed on every
run and the final count is asserted-visible in the output.

The lambda cases name code in other languages; the harness keeps a
`lambdas` table keyed by test name, filled in M5 with Swift equivalents.

## Consequences

- The suite is hermetic and CI needs no network for the spec.
- The spec revision is pinned and visible; updates are explicit commits.
- The expected-failure list must be maintained as milestones land; a case
  that starts passing while still listed is harmless (it is just not
  asserted), so the risk is a case that is listed as passing but fails —
  that fails the suite loudly.
