#!/usr/bin/env bash
# Build the ztOS GSI with ztOS's own installer on NixOS.
#
# Upstream does not publish the GSI tarball on GitHub releases (ztConflo's
# default download URL returns 404); its docs say to build it with
# `installer/ztos build --target gsi`. This wraps that command with the Nix
# runtime and a temporary qemu-aarch64 binfmt registration if needed.
#
# Usage: nix run .#build-gsi [-- extra installer args]
# Output: build/ztos/gsi/ztos-gsi-<VERSION>-aarch64.tar.zst (+ .sha256)
set -euo pipefail

REPO=$(git rev-parse --show-toplevel)
cd "$REPO"

if [ -d /run/wrappers/bin ]; then
	export PATH="/run/wrappers/bin:$PATH"
fi

# shellcheck source=nix/binfmt.sh
. "$REPO/nix/binfmt.sh"
ensure_qemu_aarch64_binfmt

for need in \
	installer/ztos \
	os/packages/common \
	sdk/ztos_sdk/cli.py \
	sdk/launcher/prebuilt/ztos-launch-aarch64 \
	sdk/native/prebuilt/aarch64/libztos-render.so \
	prebuilts/ztOSAndroidRuntimeV1/packages/SHA256SUMS \
	prebuilts/ztos-media/ztos-media.tar.xz.partaa; do
	if [ ! -e "$need" ]; then
		echo "error: missing $need" >&2
		echo "error: this ztOS checkout is sparse; run 'git sparse-checkout disable' in the repo and retry" >&2
		exit 1
	fi
done

if [ "$(id -u)" != 0 ] && ! grep -q "^$(id -un):" /etc/subuid 2>/dev/null; then
	echo "error: no /etc/subuid range for $(id -un)" >&2
	echo "hint: on NixOS add to configuration.nix and rebuild:" >&2
	echo "  users.users.$(id -un).subUidRanges = [ { start = 100000; count = 65536; } ];" >&2
	echo "  users.users.$(id -un).subGidRanges = [ { start = 100000; count = 65536; } ];" >&2
	exit 1
fi

exec python3 installer/ztos build --target gsi --password ztos "$@"
