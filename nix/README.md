# ztOS on NixOS: OnePlus 6 (enchilada) target

The flake exposes ztConflo, the enchilada registry entry and the ztOS GSI
builder so a build and flash run entirely from NixOS.

## Prerequisites

- The ztOS checkout must be complete (not sparse): if
  `prebuilts/ztOSAndroidRuntimeV1/packages` is missing, run
  `git sparse-checkout disable` in the repo.
- `sudo` access (ztConflo builds root-owned files; pmbootstrap uses chroot).
- aarch64 emulation. Either enable it persistently:

  ```nix
  # configuration.nix (or import the flake's nixosModules.default)
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  environment.systemPackages = [ pkgs.android-tools ];
  ```

  or let the scripts register `qemu-aarch64` temporarily for the current boot
  (they ask for sudo once). `android-tools` is bundled in the flake apps.

## Build

Upstream does **not** publish the ztOS GSI tarball on GitHub releases:
ztConflo's default URL (`.../releases/download/v0.2.3/ztos-gsi-0.2.3-aarch64.tar.zst`)
returns HTTP 404. Upstream's own docs say to build it with ztOS's installer.
The flake adds that as `build-gsi`:

```sh
# 1. build the ztOS GSI (~30-60 min, ~2 GB downloads; cached in build/ztos/gsi/)
nix run .#build-gsi

# 2. check the phone resolves to the enchilada registry entry
nix run .#lookup-enchilada

# 3. build boot.img + rootfs.img into ./out/oneplus-enchilada
#    (reuses build/ztos/gsi/ztos-gsi-0.2.3-aarch64.tar.zst if present,
#     otherwise runs build-gsi automatically; builds the pmOS sdm845
#     kernel/firmware with pmbootstrap)
nix run .#build-enchilada

# 4. flash (ztConflo asks for confirmation before writing partitions)
nix run .#flash-enchilada
# show the exact fastboot commands without flashing:
nix run .#flash-enchilada -- --dry-run
```

Environment overrides for `build-enchilada`:

| Variable | Default | Purpose |
|---|---|---|
| `ZTOS_GSI` | repo `VERSION` (`0.2.3`) | GSI version, local tarball path or URL |
| `ZTOS_OUT` | `./out` | output base directory |
| `ZTOS_PMAPORTS` | ztConflo cache | local pmaports checkout |
| `ZTOS_REGISTRY` | `./nix/registry` | device registry path |

## Notes

- NixOS patches applied by the flake: ztConflo's preflight accepts `mke2fs`
  from `PATH` (it hardcoded `/usr/bin/mke2fs`), and the ztOS installer does
  the same; Qt's `uic` is exposed as `pyside6-uic` for the SDK app build.
- `nix/registry/devices/oneplus-enchilada/` is a copy of the `ztos-devices`
  branch `port/oneplus-enchilada`. Upstream `ztos-devices` is the canonical
  home for it; the copy makes the ztOS flake self-contained.
- The build needs root-owned files inside its work root, so ztConflo calls
  `sudo`; run from an interactive terminal on NixOS. If an old
  `~/.cache/ztconflo/pmbootstrap/chroot_rootfs_oneplus-enchilada` predates
  pmaports' usr-merge (`/lib -> usr/lib`), the script zaps pmbootstrap's
  chroots before building so the new kernel modules path triggers work.
- The GSI build check (`ztos-ial check`) runs an aarch64 binary through
  binfmt; use `boot.binfmt.emulatedSystems` or let the script register it.
- Status of the target is `untested`: after a real boot run
  `nix run .#promote-enchilada` (or `ztconflo promote oneplus-enchilada`) to
  fill the hardware checklist and move the registry entry forward.
