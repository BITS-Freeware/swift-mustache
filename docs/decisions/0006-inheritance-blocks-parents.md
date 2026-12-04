# 0006 — Inheritance: block/parent rendering

## Context

The `~inheritance.json` module adds two tags:

- `{{$name}} ... {{/name}}` — a **block**: a named, overridable region.
- `{{<name}} ... {{/name}}` — a **parent** (parametric partial): injects an
  external template and lets the child override the parent's blocks.

The spec (overview) says: a parent is like a partial but may contain block
arguments; the parent is rendered against the local context; a block inside a
parent marks a position that can be overridden by a same-named block in the
child; a block outside any parent renders its own body (the default).

The tricky part is **indentation**: when a block is overridden, the override's
lines must be re-indented to match the indentation the parent's block had
("Block reindentation", "Intrinsic indentation", "Nested block reindentation").

## Decision

1. **New nodes.** `Node.block(name:body:bodyText:line:column:)` and
   `Node.parent(name:body:indent:line:column:)`. Both are section-like (a body
   plus a matching `{{/name}}`). The parser gains `Tag.blockStart` and
   `Tag.parentStart`; both are standalone-eligible.

2. **Override resolution is a pure tree transform.** A helper
   `applyOverrides(parentNodes, childNodes, context)` walks the parent tree and
   returns a new tree where each parent block is replaced by the child's
   override (recursively applying the override's own overrides), or kept as-is
   when the child provides none. Blocks are matched by name; the *first*
   same-named block in the child wins. This handles multi-level inheritance and
   recursion (a parent that references itself) because the transform is
   structural and the renderer bounds depth.

3. **Indentation.** Each block node records the leading whitespace of its
   standalone line (`indent`). When an override replaces a parent block, the
   override's rendered text is re-indented by the parent block's `indent`
   (the existing `reindent` helper). This matches "Block reindentation" and
   "Intrinsic indentation".

4. **Parent = partial + overrides.** A parent resolves its template through the
   same `PartialResolver` as `{{>name}}`, re-indents it by the parent's own
   standalone indent, parses it, applies the child's overrides, then renders.
   A missing parent renders nothing (like a missing partial).

5. **Blocks outside a parent** render their own body (the default content).
   **Data never overrides a block** ("Data does not override block"): a block
   name is resolved structurally, not against the context.

## Consequences

- `{{<name}}` is no longer treated as a plain partial; it is a parent tag.
  (The previous code parsed it as a variable — it never worked.)
- The override transform runs at render time (per render), so a parsed template
  can be rendered against different data/overrides.
- Recursion is bounded by `maxPartialDepth` (shared with partials).
