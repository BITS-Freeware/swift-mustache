import Foundation
import Mustache

// M7 benchmark: render a 200-row table template 10,000 times.
// Usage: bench [iterations]   (default 10_000)

let iterations = CommandLine.arguments.count > 1
    ? (Int(CommandLine.arguments[1]) ?? 10_000)
    : 10_000

// The template renders a 200-row table from a `rows` list.
let templateText = """
<table>
{{#rows}}<tr><td>{{id}}</td><td>{{name}}</td><td>{{value}}</td></tr>
{{/rows}}</table>
"""

let rows: [[String: Any]] = (0..<200).map { i in
    ["id": i, "name": "row-\(i)", "value": i * 2]
}
let data: [String: Any] = ["rows": rows]

func now() -> Double { Date().timeIntervalSinceReferenceDate }

// Parse once, outside the timed loop.
let parseStart = now()
let template = try Template.parse(templateText)
let parseSeconds = now() - parseStart

// Warm up so the first render does not pay lazy costs.
for _ in 0..<100 {
    _ = try template.render(data: data)
}

let start = now()
var outputBytes = 0
for _ in 0..<iterations {
    let out = try template.render(data: data)
    outputBytes = out.utf8.count
}
let totalSeconds = now() - start

let avgMicros = totalSeconds * 1_000_000 / Double(iterations)
let parseMicros = parseSeconds * 1_000_000

print("mustache-bench")
print("rows: 200")
print("iterations: \(iterations)")
print(String(format: "parse: %.1f us", parseMicros))
print(String(format: "render total: %.3f s", totalSeconds))
print(String(format: "render avg: %.1f us", avgMicros))
print("output bytes: \(outputBytes)")
