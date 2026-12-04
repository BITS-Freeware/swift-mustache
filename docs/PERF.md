# Performance

Benchmark: render a 200-row table template 10,000 times.

- Template: a `<table>` with a `{{#rows}}` section; each row renders `id`, `name`, `value`.
- Data: 200 rows, built once before the timed loop.
- The template is parsed once, outside the timed loop.
- 100 warm-up renders precede the timed loop.
- The binary is built in release mode (`swift build -c release`).
- Run with `scripts/bench.sh` (also run by `scripts/check.sh` in full mode).

<!-- latest-run:begin -->
## Latest run (2026-12-04)

```
mustache-bench
rows: 200
iterations: 10000
parse: 41.0 us
render total: 2.660 s
render avg: 266.0 us
output bytes: 9741
```
<!-- latest-run:end -->



