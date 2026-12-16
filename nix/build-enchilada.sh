#!/usr/bin/env bash
# Build a flashable ztOS image for the OnePlus 6 (enchilada) with ztConflo.
#
# ztConflo needs the ztOS GSI, builds the postmarketOS mainline sdm845
# kernel/firmware with pmbootstrap and assembles the device layer from the
# registry entry in nix/registry. Upstream does not publish the GSI tarball
# (the release asset URL is 404), so if no local GSI exists this script builds
# it first with the ztOS installer (`nix run .#build-gsi`).
#
# Needs sudo (pmbootstrap chroot, root-owned rootfs, temporary binfmt
# registration if binfmt is not enabled in NixOS). See nix/README.md.
#
# Usage: nix run .#build-enchilada [-- extra ztconflo args]
# Environment:
#   ZTOS_GSI       GSI version, local tarball path or URL (default: repo VERSION, 0.2.3)
#   ZTOS_OUT       output base directory (default: ./out -> out/oneplus-enchilada)
#   ZTOS_PMAPORTS  pmaports checkout (default: ztConflo's ~/.cache/ztconflo/pmaports)
#   ZTOS_REGISTRY  registry path (default: ./nix/registry)
set -euo pipefail

REPO=$(git rev-parse --show-toplevel)
cd "$REPO"
REG=${ZTOS_REGISTRY:-$REPO/nix/registry}
OUT=${ZTOS_OUT:-$REPO/out}
GSI_VERSION=$(tr -d ' \n' < "$REPO/VERSION" | cut -d- -f1)
GSI=${ZTOS_GSI:-$GSI_VERSION}

if [ -d /run/wrappers/bin ]; then
	export PATH="/run/wrappers/bin:$PATH"
fi

if ! command -v python3 >/dev/null 2>&1; then
	echo "error: python3 not found (run through: nix run .#build-enchilada)" >&2
	exit 1
fi
if [ -z "${PYTHONPATH:-}" ] || ! python3 -c 'import ztconflo' >/dev/null 2>&1; then
	echo "error: ztconflo not importable (run through: nix run .#build-enchilada)" >&2
	exit 1
fi

# shellcheck source=nix/binfmt.sh
. "$REPO/nix/binfmt.sh"
ensure_qemu_aarch64_binfmt

# pmaports enables usr-merge (/lib -> usr/lib); a rootfs chroot created by an
# older pmaports has a real /lib directory, so packages that install under
# /usr/lib (the kernel's modules) make the kmod trigger look for missing
# /lib/modules/<ver>. Drop such stale chroots so pmbootstrap recreates them.
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/ztconflo
ROOTFS_CHROOT="$CACHE/pmbootstrap/chroot_rootfs_oneplus-enchilada"
if [ -d "$ROOTFS_CHROOT" ] && [ -e "$ROOTFS_CHROOT/lib" ] && [ ! -L "$ROOTFS_CHROOT/lib" ]; then
	echo "== stale pre-usrmerge rootfs chroot found; zapping pmbootstrap chroots =="
	if command -v pmbootstrap >/dev/null 2>&1; then
		pmbootstrap -c "$CACHE/pmbootstrap/pmbootstrap.cfg" \
			--work "$CACHE/pmbootstrap" \
			--aports "${ZTOS_PMAPORTS:-$CACHE/pmaports}" \
			-y zap
	else
		sudo rm -rf "$ROOTFS_CHROOT"
	fi
fi

run_build_gsi() {
	if [ -n "${ZTOS_BUILD_GSI:-}" ] && [ -x "$ZTOS_BUILD_GSI" ]; then
		"$ZTOS_BUILD_GSI"
	else
		python3 "$REPO/installer/ztos" build --target gsi --password ztos
	fi
}

GSI_ARG="$GSI"
case "$GSI" in
http://* | https://* | *.zst | *.gz | */*) ;;
*)
	LOCAL_GSI="$REPO/build/ztos/gsi/ztos-gsi-$GSI-aarch64.tar.zst"
	if [ -f "$LOCAL_GSI" ]; then
		GSI_ARG="$LOCAL_GSI"
	elif [ "$GSI" = "$GSI_VERSION" ]; then
		case " $* " in
		*--dry-run*)
			# do not spend an hour building the GSI for a dry run; let ztConflo
			# print what it would do with the version
			;;
		*)
			echo "== no published ztOS GSI $GSI (upstream release asset is 404); building it locally =="
			run_build_gsi
			GSI_ARG="$LOCAL_GSI"
			;;
		esac
	fi
	;;
esac

args=(build oneplus-enchilada --registry "$REG" --gsi "$GSI_ARG" --out "$OUT")
if [ -n "${ZTOS_PMAPORTS:-}" ]; then
	args+=(--pmaports "$ZTOS_PMAPORTS")
fi
exec python3 -m ztconflo "${args[@]}" "$@"
