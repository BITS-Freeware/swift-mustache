# 0008 — Printer: inverse of the parser for the lossless grammar

## Context

M6 requires a **printer**: a function that writes a parsed `Template` back to
text. The natural contract is that printing is the inverse of parsing, so that
a template can be round-tripped (`print(parse(s)) == s`) and, by extension,
rendered identically before and after a round trip.

The parser is **lossy** in exactly two ways:

- **Comments** (`{{! ... }}`) are dropped entirely — no node is produced.
- **Standalone tags** consume their surrounding line ending, so the original
  line break is not stored.

It is also **normalizing** in one way: the unescaped-variable spellings
`{{{name}}}` and `{{&name}}` parse to the same `variable(escaped: false)` node,
and the parser trims whitespace around names. So the original spelling of a
tag is not always recoverable.

## Decision

The printer is the inverse of the parser for the **lossless grammar** — the
subset of templates for which no information is lost:

- **Canonical tag forms**: no extra whitespace inside the delimiters (names are
  written with no surrounding spaces, so trimming is a no-op).
- **No comments** (the parser drops them).
- **No standalone tags** (the parser consumes their line endings).

For a template in this grammar, `print(parse(s)) == s` exactly.

The printer is **stateful**: it tracks the active delimiters as it walks the
tree. A `setDelimiters` node stores the *new* delimiters, so the old ones are
reconstructable by walking in order. Every tag is emitted with the delimiters
in force at that point, and a `setDelimiters` node is emitted with the
delimiters in force *before* the change, then the active pair is updated. This
makes set-delimiter templates round-trip too.

Unescaped variables are emitted in the canonical triple-stash form
(`{{{name}}}` under the default delimiters); the ampersand form is a different
spelling of the same node and is normalized away.

## Consequences

- `print(parse(s)) == s` for every template in the lossless grammar, which
  makes rendering identical before and after a round trip (the same text
  renders the same).
- The 1,000-seed round-trip test generates templates in the lossless grammar
  (canonical tags, no comments, and every tag immediately followed by a
  non-whitespace character so no tag is ever standalone) and asserts exact
  round-trip plus render-equality.
- Templates with comments or standalone tags do **not** round-trip exactly
  (the dropped/line-ending content is unrecoverable); this is inherent to the
  parser, not a printer bug.
- M6 (templates as values) is complete: `Template`/`Node` are `Sendable`,
  rendering is thread-safe, `TemplateCache` is a thread-safe name-keyed cache,
  and the printer round-trips the lossless grammar.
