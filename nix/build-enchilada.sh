#!/usr/bin/env bash
# Build a flashable ztOS image for the OnePlus 6 (enchilada) with ztConflo.
#
# ztConflo fetches the ztOS GSI (default 0.2.3), builds the postmarketOS
# mainline sdm845 kernel/firmware with pmbootstrap and assembles the device
# layer from the registry entry in nix/registry. Needs sudo (pmbootstrap
# chroot, root-owned rootfs) and aarch64 binfmt emulation (see nix/README.md).
#
# Usage: nix run .#build-enchilada [-- extra ztconflo args]
# Environment:
#   ZTOS_GSI       GSI version, path or URL (default: 0.2.3)
#   ZTOS_OUT       output base directory (default: ./out -> out/oneplus-enchilada)
#   ZTOS_PMAPORTS  pmaports checkout (default: ztConflo's ~/.cache/ztconflo/pmaports)
#   ZTOS_REGISTRY  registry path (default: ./nix/registry)
set -euo pipefail

REPO=$(git rev-parse --show-toplevel)
cd "$REPO"
REG=${ZTOS_REGISTRY:-$REPO/nix/registry}
OUT=${ZTOS_OUT:-$REPO/out}
GSI=${ZTOS_GSI:-0.2.3}

if ! command -v python3 >/dev/null 2>&1; then
	echo "error: python3 not found (run through: nix run .#build-enchilada)" >&2
	exit 1
fi
if [ -z "${PYTHONPATH:-}" ] || ! python3 -c 'import ztconflo' >/dev/null 2>&1; then
	echo "error: ztconflo not importable (run through: nix run .#build-enchilada)" >&2
	exit 1
fi

args=(build oneplus-enchilada --registry "$REG" --gsi "$GSI" --out "$OUT")
if [ -n "${ZTOS_PMAPORTS:-}" ]; then
	args+=(--pmaports "$ZTOS_PMAPORTS")
fi
exec python3 -m ztconflo "${args[@]}" "$@"
