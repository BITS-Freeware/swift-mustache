# 0007 — Dynamic partials (`{{>*name}}`)

## Context

The `~dynamic-names.json` module adds the **dynamic partial** tag
`{{>*name}}`. Unlike a normal partial `{{>name}}` (whose name is a literal),
a dynamic partial's name is a **dotted name resolved once against the
context**: the value it resolves to is the partial name.

The spec defines two negative cases that pin down what *not* to do:

- **Double Dereferencing** (`{{>**dynamic}}`): the `**` is *not* a
  "resolve twice" operator. The name is `*dynamic` (one star stripped),
  which does not resolve to a string, so nothing renders.
- **Composed Dereferencing** (`{{>*foo.*bar}}`): the `*` inside a dotted
  name is *not* a "resolve this segment" operator. The whole name is
  `foo.*bar`, resolved as a single dotted lookup; it does not resolve to a
  string, so nothing renders.

Both cases expect the empty string.

## Decision

- The parser, in its `case ">"` branch, strips a single leading `*` from the
  partial name. If one was present, it emits a `dynamicPartial` node carrying
  the remaining dotted name; otherwise it emits a normal `partial` node.
- The renderer resolves the dotted name **once** with the same `lookup` used
  for interpolation. If the result is a string, that string is the partial
  name and is rendered (with the same standalone-indentation and recursion
  rules as a normal partial). If the lookup fails or the result is not a
  string, nothing renders.
- No special handling for `**` or for `*` inside a dotted name: both are
  treated as ordinary (non-resolving) name characters, so the two negative
  cases pass by natural lookup failure.

## Consequences

- All 21 `~dynamic-names.json` cases pass, including the two negative
  dereferencing cases.
- A dynamic partial that resolves to a name not present in the partial
  resolver renders nothing (consistent with a missing normal partial).
- Conformance is now 194/194; M5 (optional modules) is complete.
