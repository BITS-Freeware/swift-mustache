#!/bin/sh
# Runs exactly what CI runs: build, tests, and the quick benchmark (M7+).
# Usage: scripts/check.sh            full
#        scripts/check.sh --quick    skip the benchmark
set -eu

cd "$(dirname "$0")/.."

if [ "${1:-}" = "--quick" ]; then
    echo "::notice::check begin (quick)"
    swift build
    swift test
    echo "::notice::check done (quick)"
else
    echo "::notice::check begin"
    swift build
    swift test
    if [ -x scripts/bench.sh ]; then
        scripts/bench.sh
    fi
    echo "::notice::check done"
fi
