{
  description = "ztOS development shell and NixOS build/flash support for the Arch Linux ARM port";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    ztconflo = {
      url = "github:Zerone-Laboratories/ztconflo";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      ztconflo,
      ...
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      # The installer boots the Arch Linux ARM disk through aarch64 UEFI. On an
      # ARM host that is the native firmware; on x86-64 QEMU needs the
      # aarch64 build of the same firmware.
      aarch64Firmware =
        pkgs:
        if pkgs.stdenv.hostPlatform.isAarch64 then pkgs.OVMF else pkgs.pkgsCross.aarch64-multiplatform.OVMF;

      # ztOS's SDK compiles .ui files by calling pyside6-uic or /usr/lib/qt6/uic.
      # NixOS has neither path, so provide the standard name as a wrapper over Qt's uic.
      mkPyside6Uic = pkgs: pkgs.writeShellScriptBin "pyside6-uic" ''exec ${pkgs.qt6.qtbase}/libexec/uic -g python "$@"'';

      mkDevShell =
        pkgs:
        let
          ovmf = aarch64Firmware pkgs;
        in
        pkgs.mkShell {
          packages = with pkgs; [
            # C toolchain and the ztMETRO build
            bashInteractive
            coreutils
            findutils
            diffutils
            gnused
            gnugrep
            gawk
            gnutar
            gzip
            bzip2
            patch
            pkg-config
            gnumake
            cmake
            ninja
            meson
            gcc
            zlib
            glib
            wayland-scanner
            wayland
            wayland-protocols
            wlroots_0_20
            libxkbcommon
            cairo
            pango
            librsvg
            gdk-pixbuf
            pixman
            libdrm
            libGL
            mesa
            libinput
            libpulseaudio
            polkit
            systemd

            # Arch Linux ARM image and disk tooling
            python3
            fakeroot
            libarchive
            util-linux
            dosfstools
            mtools
            e2fsprogs
            gptfdisk
            parted
            cpio
            xz
            zstd
            unzip
            zip

            # Kernel and boot image work
            bc
            bison
            flex
            elfutils
            openssl
            ncurses
            perl
            pahole
            kmod
            dtc
            rsync
            file
            which

            # Networking, devices and screenshots
            git
            curl
            wget
            openssh
            socat
            android-tools
            heimdall
            arch-install-scripts
            imagemagick
            (mkPyside6Uic pkgs)

            # The emulator: system and user mode QEMU, its tools, and the
            # aarch64 UEFI firmware that the installer passes with -bios.
            qemu
            qemu-utils
            (pkgs.pkgsStatic.qemu-user)
            ovmf
          ];

          shellHook = ''
            export ZTOS_EDK2="${ovmf.fd}/FV"

            echo "ztOS development shell (Arch Linux ARM port)"
            echo "  installer: ./installer/ztos --help"
            echo "  emulator:  ./installer/ztos emulator"
            echo "  firmware:  $ZTOS_EDK2"
          '';
        };

      # Tools and wrapper scripts for the OnePlus 6 (enchilada) target.
      mkEnchilada =
        pkgs:
        let
          pythonTextual = pkgs.python3.withPackages (ps: [ ps.textual ]);
          pyside6Uic = mkPyside6Uic pkgs;
          # ztConflo's preflight checks /usr/bin/mke2fs (Arch-only path); NixOS
          # keeps it in the Nix store, so resolve it through PATH instead.
          ztconfloPatched = pkgs.runCommand "ztconflo-nixos-patched" { } ''
            cp -r ${ztconflo} $out
            chmod -R u+w $out
            sed -i 's#return Path("/usr/bin/mke2fs").exists()#return shutil.which("mke2fs") is not None#' $out/ztconflo/setup.py
            sed -i 's#return "/usr/bin/mke2fs"#return shutil.which("mke2fs") or "mke2fs"#' $out/ztconflo/setup.py
          '';
          ztconfloRuntime = with pkgs; [
            bashInteractive
            coreutils
            git
            pythonTextual
            pmbootstrap
            # static so binfmt F (fix-binary) works inside the phone chroot
            (pkgs.pkgsStatic.qemu-user)
            android-tools
            arch-install-scripts
            libarchive
            util-linux
            multipath-tools
            e2fsprogs
            dosfstools
            mtools
            dtc
            heimdall
            openssl
            gnutar
            gzip
            bzip2
            xz
            zstd
            cpio
            kmod
            curl
            wget
            rsync
            file
            fakeroot
            findutils
            gnugrep
            gnused
            gawk
            pyside6Uic
          ];
          ztconfloEnv = ''
            export PYTHONPATH="${ztconfloPatched}''${PYTHONPATH:+:$PYTHONPATH}"
          '';
          mkWrapper =
            name: script: extraArgs:
            pkgs.writeShellApplication {
              inherit name;
              runtimeInputs = ztconfloRuntime;
              text = ''
                ${ztconfloEnv}
                exec bash ${script} ${extraArgs}
              '';
            };
          buildGsi = mkWrapper "ztos-build-gsi" ./nix/build-gsi.sh "\"$@\"";
          buildEnchilada = pkgs.writeShellApplication {
            name = "ztos-build-enchilada";
            runtimeInputs = ztconfloRuntime;
            text = ''
              ${ztconfloEnv}
              export ZTOS_BUILD_GSI="${buildGsi}/bin/ztos-build-gsi"
              exec bash ${./nix/build-enchilada.sh} "$@"
            '';
          };
          flashEnchilada = mkWrapper "ztos-flash-enchilada" ./nix/flash-enchilada.sh "\"$@\"";
          lookupEnchilada = mkWrapper "ztos-lookup-enchilada" ./nix/build-enchilada.sh "";
          promoteEnchilada = pkgs.writeShellApplication {
            name = "ztos-promote-enchilada";
            runtimeInputs = ztconfloRuntime ++ [ pkgs.openssh ];
            text = ''
              ${ztconfloEnv}
              repo=$(git rev-parse --show-toplevel)
              cd "$repo"
              exec python3 -m ztconflo promote oneplus-enchilada \
                --registry "$repo/nix/registry" "$@"
            '';
          };
        in
        {
          packages = {
            build-enchilada = buildEnchilada;
            build-gsi = buildGsi;
            flash-enchilada = flashEnchilada;
            promote-enchilada = promoteEnchilada;
          };
          apps = {
            build-enchilada = {
              type = "app";
              program = "${buildEnchilada}/bin/ztos-build-enchilada";
            };
            build-gsi = {
              type = "app";
              program = "${buildGsi}/bin/ztos-build-gsi";
            };
            flash-enchilada = {
              type = "app";
              program = "${flashEnchilada}/bin/ztos-flash-enchilada";
            };
            promote-enchilada = {
              type = "app";
              program = "${promoteEnchilada}/bin/ztos-promote-enchilada";
            };
            lookup-enchilada = {
              type = "app";
              program = "${pkgs.writeShellApplication {
                name = "ztos-lookup-enchilada";
                runtimeInputs = ztconfloRuntime;
                text = ''
                  ${ztconfloEnv}
                  repo=$(git rev-parse --show-toplevel)
                  cd "$repo"
                  exec python3 -m ztconflo lookup oneplus-enchilada \
                    --registry "$repo/nix/registry" "$@"
                '';
              }}/bin/ztos-lookup-enchilada";
            };
            default = {
              type = "app";
              program = "${buildEnchilada}/bin/ztos-build-enchilada";
            };
          };
        };
    in
    {
      devShells = forAllSystems (pkgs: {
        default = mkDevShell pkgs;
      });

      packages = forAllSystems (system: (mkEnchilada system).packages);
      apps = forAllSystems (system: (mkEnchilada system).apps);

      nixosModules.default =
        {
          lib,
          pkgs,
          ...
        }:
        {
          boot.binfmt.emulatedSystems = lib.mkAfter [ "aarch64-linux" ];
          environment.systemPackages = lib.mkAfter [ pkgs.android-tools ];
        };

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
