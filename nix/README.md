# ztOS on NixOS: OnePlus 6 (enchilada) target

The flake exposes ztConflo and the enchilada registry entry so a build and
flash run entirely from NixOS:

```sh
# NixOS: enable aarch64 binfmt (the module also adds pkgs.android-tools)
nixos-rebuild switch --flake .#nixosModule   # or import nixosModules.default
# or manually, in configuration.nix:
#   boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
#   environment.systemPackages = [ pkgs.android-tools ];
# (current systemd uaccess rules grant the logged-in user fastboot/adb access;
#  android-udev-rules was removed from nixpkgs in favour of them)

# check that the phone resolves to the enchilada registry entry
nix run .#lookup-enchilada

# build boot.img + rootfs.img into ./out/oneplus-enchilada
# (downloads the ztOS GSI 0.2.3, builds the pmOS sdm845 kernel/firmware)
nix run .#build-enchilada

# flash (ztConflo asks for confirmation before writing partitions)
nix run .#flash-enchilada
# show the exact fastboot commands without flashing:
nix run .#flash-enchilada -- --dry-run
```

Environment overrides for `build-enchilada`:

| Variable | Default | Purpose |
|---|---|---|
| `ZTOS_GSI` | `0.2.3` | GSI version, local tarball path or URL |
| `ZTOS_OUT` | `./out` | output base directory |
| `ZTOS_PMAPORTS` | ztConflo cache | local pmaports checkout |
| `ZTOS_REGISTRY` | `./nix/registry` | device registry path |

Notes:

- `nix/registry/devices/oneplus-enchilada/` is a copy of the `ztos-devices`
  branch `port/oneplus-enchilada`. Upstream `ztos-devices` is the canonical
  home for it; the copy makes the ztOS flake self-contained.
- The build needs root-owned files inside its work root, so ztConflo calls
  `sudo`; run from an interactive terminal on NixOS.
- The GSI build check (`ztos-ial check`) runs an aarch64 binary through
  binfmt; without `boot.binfmt.emulatedSystems = [ "aarch64-linux" ]` it
  stops with a `qemu-user` error.
- Status of the target is `untested`: after a real boot run
  `nix run .#promote-enchilada` (or `ztconflo promote oneplus-enchilada`) to
  fill the hardware checklist and move the registry entry forward.
