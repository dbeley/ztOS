# Register a qemu-aarch64 binfmt handler for the current boot (temporary).
# Sourced by build-gsi.sh and build-enchilada.sh; the wrapper scripts put
# qemu-user on PATH. On NixOS with boot.binfmt.emulatedSystems this is a no-op.

ensure_qemu_aarch64_binfmt() {
	local entry=/proc/sys/fs/binfmt_misc/qemu-aarch64
	local qemu
	if [ -e "$entry" ]; then
		# F (fix-binary) preloads the interpreter, so it also works inside
		# the Arch Linux ARM chroots (where /nix/store does not exist).
		if grep -q '^flags:.*F' "$entry" 2>/dev/null; then
			return 0
		fi
		echo "== existing qemu-aarch64 binfmt lacks F (fix-binary); replacing it temporarily for chroot builds ==" >&2
		echo -1 | sudo tee "$entry" >/dev/null || true
	fi
	qemu=$(command -v qemu-aarch64 || true)
	if [ -z "$qemu" ]; then
		echo "error: qemu-aarch64 not found in PATH (run through the flake app)" >&2
		return 1
	fi
	echo "== registering qemu-aarch64 binfmt (temporary until reboot; needs sudo) ==" >&2
	sudo mkdir -p /run/binfmt
	sudo ln -sf "$qemu" /run/binfmt/qemu-aarch64
	if ! mountpoint -q /proc/sys/fs/binfmt_misc; then
		sudo mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc
	fi
	printf '%s' ':qemu-aarch64:M:0:\x7fELF\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\xb7\x00:\xff\xff\xff\xff\xff\xff\xff\x00\xff\xff\xff\xff\xff\xff\x00\xff\xfe\xff\xff\xff:/run/binfmt/qemu-aarch64:PF' \
		| sudo tee /proc/sys/fs/binfmt_misc/register >/dev/null
	if [ ! -e "$entry" ]; then
		echo "error: failed to register qemu-aarch64 binfmt" >&2
		return 1
	fi
}
