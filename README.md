# swift-mustache

Mustache templates for Swift: logic-less rendering held to the official Mustache spec, with partials, lambdas, inheritance and dynamic names. No dependencies. Works on macOS, iOS and Linux.

Status: 0.1.0. See `ROADMAP.md` and `STATUS.md`. License: MIT.

## Install

Add the package to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/BITS-Freeware/swift-mustache.git", from: "0.1.0"),
],
```

and link the `Mustache` product to your target.

## Quick start

```swift
import Mustache

let template = try Template.parse("Hello, {{name}}!")
let out = try template.render(data: ["name": "alice"])
// out == "Hello, alice!"
```

`Template.parse` throws `MustacheError` on a malformed template. `render` throws on a lookup or rendering problem.

## Data

`render(data:)` takes any value and converts it with `ValueBuilder.build`:

- `String` → text
- `Int`, `Double`, `Bool` → numbers and booleans
- `[String: Any]` → a mapping (a "context")
- `[Any]` → a list
- `nil` / `NSNull` → null
- `(String) -> String` → a lambda

A plain `[String: Any]` is the usual case:

```swift
let data: [String: Any] = [
    "name": "alice",
    "age": 30,
    "tags": ["swift", "mustache"],
]
```

### Interpolation

`{{name}}` looks up `name` in the current context and HTML-escapes the result. `{{{name}}}` (or `{{&name}}`) does not escape.

```swift
let t = try Template.parse("{{escaped}} / {{{unescaped}}}")
try t.render(data: ["escaped": "<a>", "unescaped": "<a>"])
// "&lt;a&gt; / <a>"
```

### Sections

`{{#list}}…{{/list}}` renders its body once per element of `list`. Inside the body, the element becomes the current context, so `{{.}}` (or `{{name}}` on a mapping) refers to it.

```swift
let t = try Template.parse("{{#items}}[{{.}}]{{/items}}")
try t.render(data: ["items": ["a", "b", "c"]])
// "[a][b][c]"
```

A section whose value is falsey (null, `false`, or an empty list) renders nothing.

### Inverted sections

`{{^name}}…{{/name}}` renders its body when `name` is falsey.

```swift
let t = try Template.parse("{{^items}}empty{{/items}}")
try t.render(data: ["items": [Any]()])
// "empty"
```

### Comments

`{{! … }}` is ignored.

## Partials

`{{>name}}` inserts the partial `name`. Pass a `PartialResolver` to `render`:

```swift
let partials = PartialResolver.dictionary([
    "row": "<tr><td>{{name}}</td></tr>",
])
let t = try Template.parse("<table>{{#rows}}{{>row}}{{/rows}}</table>")
try t.render(data: ["rows": [["name": "alice"]]], partials: partials)
// "<table><tr><td>alice</td></tr></table>"
```

Resolvers:

- `PartialResolver.dictionary([String: String])` — look up by name.
- `PartialResolver.folder("/path")` — read `name` from `path/name` (or `name.mustache`).
- `PartialResolver { name in … }` — any closure returning the partial text or `nil`.

### Dynamic partials

`{{>*name}}` resolves the partial name from the value of `name` (a dotted lookup is allowed).

```swift
let partials = PartialResolver.dictionary(["a": "A", "b": "B"])
let t = try Template.parse("{{>*which}}")
try t.render(data: ["which": "b"], partials: partials)
// "B"
```

## Inheritance

`{{<parent}}` pulls in a parent template. A block `{{$name}}…{{/name}}` in the parent defines default content; a child can override it by defining a block with the same name.

```swift
let partials = PartialResolver.dictionary([
    "page": "<html><body>{{$content}}default{{/content}}</body></html>",
])
let t = try Template.parse("{{<page}}{{$content}}<p>hi</p>{{/content}}{{/page}}")
try t.render(data: [:], partials: partials)
// "<html><body><p>hi</p></body></html>"
```

Without an override, the parent's default content is used:

```swift
let t = try Template.parse("{{<page}}{{/page}}")
try t.render(data: [:], partials: partials)
// "<html><body>default</body></html>"
```

## Lambdas

A value that is a `(String) -> String` closure is called with the section's text and the result is inserted (unescaped).

```swift
let data: [String: Any] = ["upper": { (s: String) in s.uppercased() }]
let t = try Template.parse("{{#upper}}hello{{/upper}}")
try t.render(data: data)
// "HELLO"
```

## Set delimiters

`{{=<% %>=}}` switches the tag delimiters for the rest of the template.

```swift
let t = try Template.parse("{{=<% %>=}}<% name %>")
try t.render(data: ["name": "alice"])
// "alice"
```

## Reusing a template

Parse once, render many times. `Template` is `Sendable`, so a parsed template can be shared across tasks.

```swift
let t = try Template.parse("Hello, {{name}}!")
let a = try t.render(data: ["name": "alice"])
let b = try t.render(data: ["name": "bob"])
```

## Caching named templates

`TemplateCache` parses each named template once and hands back the parsed `Template`. It is thread-safe.

```swift
let cache = TemplateCache(resolver: PartialResolver.dictionary([
    "greeting": "Hello, {{name}}!",
]))
let t = try cache.template(named: "greeting")
try t.render(data: ["name": "alice"])
// "Hello, alice!"
```

## Performance

See `docs/PERF.md`. A 200-row table template renders in roughly 270 microseconds per render in a release build on Apple silicon.
