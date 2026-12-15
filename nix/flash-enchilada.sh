#!/usr/bin/env bash
# Flash a ztOS build for the OnePlus 6 (enchilada) using ztConflo's flash
# script (it prints the partitions and asks before writing userdata).
#
# Usage: nix run .#flash-enchilada [-- [--dry-run] [--out DIR]]
# Environment:
#   ZTOS_OUT       output base directory (default: ./out)
#   ZTOS_REGISTRY  registry path (default: ./nix/registry)
set -euo pipefail

REPO=$(git rev-parse --show-toplevel)
cd "$REPO"
REG=${ZTOS_REGISTRY:-$REPO/nix/registry}
OUT=${ZTOS_OUT:-$REPO/out}

if [ -z "${PYTHONPATH:-}" ] || ! python3 -c 'import ztconflo' >/dev/null 2>&1; then
	echo "error: ztconflo not importable (run through: nix run .#flash-enchilada)" >&2
	exit 1
fi

exec python3 -m ztconflo flash oneplus-enchilada --registry "$REG" --out "$OUT" "$@"
