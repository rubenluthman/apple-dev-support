#!/usr/bin/env bash
main() {
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

# A machine-wide lock for memory-heavy jobs, if `heavy-run` is installed; otherwise run directly (CI, other computers).
heavy() { if command -v heavy-run >/dev/null 2>&1; then heavy-run "$@"; else "$@"; fi; }

# Docs are files no build reads, no script generates and no package ships (`docs_only` in .commit-checks.json).
if scripts/commit-checks docs-only; then DOCS_ONLY=1; else DOCS_ONLY=0; fi

failed=0
fail() {
  echo "✗ $1" >&2
  failed=1
}

if [ "$DOCS_ONLY" -eq 1 ]; then
  echo "1. Skipping the Swift build and tests: docs-only change."
elif [ ! -f Package.swift ]; then
  echo "1. No Package.swift yet: skipping the Swift build and tests."
else
  echo "1. Swift build and tests (queue behind other heavy jobs if heavy-run is installed)..."
  heavy swift build -Xswiftc -strict-concurrency=complete || fail "Swift build failed"
  heavy swift test || fail "Swift test suite failed"
fi

echo "2. Shared commit checks (links, house style, secrets, paths, emails, hooks, decision records)..."
scripts/commit-checks verify || fail "shared commit checks failed"

if [ "$failed" -ne 0 ]; then
  echo "✗ Verification failed." >&2
  exit 1
fi
echo "✓ All checks passed."
}
main "$@"; exit
