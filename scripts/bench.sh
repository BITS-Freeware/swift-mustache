#!/bin/sh
# M7 benchmark: build and run the Bench target, record the result in docs/PERF.md.
set -eu

cd "$(dirname "$0")/.."

swift build -c release --product Bench
BIN="$(swift build -c release --show-bin-path)/Bench"

OUT="$("$BIN" 10000)"
echo "$OUT"

# Record the numbers in docs/PERF.md, replacing the "Latest run" block.
DATE="$(date -u +%Y-%m-%d)"
TMP="$(mktemp)"
{
    echo "<!-- latest-run:begin -->"
    echo "## Latest run ($DATE)"
    echo
    echo '```'
    echo "$OUT"
    echo '```'
    echo "<!-- latest-run:end -->"
} > "$TMP"

python3 - "$TMP" <<'PY'
import sys, pathlib
text = pathlib.Path("docs/PERF.md").read_text()
block = pathlib.Path(sys.argv[1]).read_text()
begin = text.index("<!-- latest-run:begin -->")
end = text.index("<!-- latest-run:end -->") + len("<!-- latest-run:end -->")
pathlib.Path("docs/PERF.md").write_text(text[:begin] + block + text[end:])
PY
rm -f "$TMP"
echo "docs/PERF.md updated"
