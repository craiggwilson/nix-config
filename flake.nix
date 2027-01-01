{
  description = "HDW Linux";

  nixConfig = {
    extra-substituters = [
      "https://vicinae.cachix.org"
      "https://mihakrumpestar.cachix.org"
      "https://noctalia.cachix.org"
      "https://nix-cache.duxlabs.dev"
    ];
    extra-trusted-public-keys = [
      "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc="
      "mihakrumpestar.cachix.org-1:7mKgpsk+9+iJcaT5DwvUtMxlJS+1GH/dlYhzoFkefJg="
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
      "dux-1:lrBykuzHKu9F6WsCbK83C9/uOrfqUY1kflRZtrUcMF0="
    ];
  };

  inputs = {
    # Personal projects. Fetched the same way on every machine; update the lock
    # with `nix flake update <input>` after pushing to the remote.
    hdwlinux-private.url = "github:craiggwilson/nix-private";
    gdmd = {
      url = "github:craiggwilson/gws-docs-markdown";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    substrate = {
      url = "github:craiggwilson/substrate";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # Regular remote flakes.

    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
    nixpkgs-stable.url = "https://channels.nixos.org/nixos-26.05/nixexprs.tar.zst";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    dgx-spark = {
      url = "github:graham33/nixos-dgx-spark/524d240f9c3383230f868e00e2007bfcd7729dc4";
      inputs.disko.follows = "disko";
      inputs.flake-parts.follows = "flake-parts";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    dux-shell = {
      url = "github:duxlabs-dev/dux-shell/v2.2.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    dux-calendar = {
      url = "github:duxlabs-dev/dux-calendar";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    dux-files = {
      url = "github:duxlabs-dev/dux-files/v2.2.2";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flake-parts.url = "github:hercules-ci/flake-parts";

    googleworkspace-cli = {
      url = "github:googleworkspace/cli";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    import-tree.url = "github:vic/import-tree";

    kolide-launcher = {
      url = "github:/kolide/nix-agent/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    musnix = {
      url = "github:musnix/musnix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Pinned to the cachix branch: always the latest cached build. Do not follow
    # nixpkgs here, or the derivation hash stops matching the binary cache.
    noctalia.url = "github:noctalia-dev/noctalia/cachix";

    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";

    nixos-hardware.url = "github:NixOS/nixos-hardware";

    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    opencode = {
      # oh-my-opencode-slim 3.0.11 requires OpenCode v2.6.0 or newer.
      url = "tarball+https://codeload.github.com/anomalyco/opencode/tar.gz/e78283a2217c8c7501c5b45a4687ab1781f8e8c2";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    openspec = {
      url = "github:Fission-AI/OpenSpec";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    panix = {
      url = "github:mihakrumpestar/panix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    skillshare = {
      url = "github:runkids/skillshare";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stable-diffusion-webui-nix = {
      url = "github:Janrupf/stable-diffusion-webui-nix/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    treefmt-nix.url = "github:numtide/treefmt-nix";

    vicinae = {
      url = "github:vicinaehq/vicinae";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    vicinae-extensions = {
      url = "github:vicinaehq/extensions";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.vicinae.follows = "vicinae";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs =
    inputs:
    let
      pins = import ./lib/pins.nix;
    in
    inputs.substrate.build.with-flake-parts { inherit inputs; } {
      imports = [
        (inputs.import-tree ./modules)
        (inputs.import-tree ./packages)
        (inputs.import-tree ./shells)
        inputs.hdwlinux-private.substrateModules.nix-private
        inputs.substrate.substrateModules.home-manager
        inputs.substrate.substrateModules.nixos
        inputs.substrate.substrateModules.overlays
        inputs.substrate.substrateModules.packages
        inputs.substrate.substrateModules.secrets
        inputs.substrate.substrateModules.shells
        inputs.substrate.substrateModules.tags
        inputs.substrate.substrateModules.wrappers
        inputs.treefmt-nix.flakeModule
      ];

      perSystem = _: {
        treefmt.config = {
          projectRootFile = "flake.nix";
          programs.nixfmt.enable = true;
          programs.deadnix.enable = true;
          programs.statix.enable = true;
        };
      };

      substrate.settings = {
        packages.namespace = "hdwlinux";

        # nixpkgs 26.11 dropped x86_64-darwin support, so the default
        # substrate system list fails to evaluate on that system.
        systems = [
          "aarch64-darwin"
          "aarch64-linux"
          "x86_64-linux"
        ];

        nixpkgsConfig.allowUnfree = true;

        homeManager.modules = [
          inputs.dux-calendar.homeModules.default
          inputs.dux-files.homeModules.dux-files
          inputs.dux-shell.homeModules.default
          inputs.noctalia.homeModules.default
          inputs.vicinae.homeManagerModules.default
          inputs.zen-browser.homeModules.default
        ];

        nixos.modules = [
          inputs.disko.nixosModules.disko
        ];

        overlays = [
          # NUR (Nix User Repository)
          inputs.nur.overlays.default

          # Rust overlay for rust-bin
          inputs.rust-overlay.overlays.default

          # Skillshare — exposes pkgs.skillshare
          inputs.skillshare.overlays.default

          # Janrupf stable-diffusion-webui — exposes pkgs.stable-diffusion-webui.{forge,comfy}
          inputs.stable-diffusion-webui-nix.overlays.default

          # opencode v2 — exposes pkgs.opencode and pkgs.opencode-desktop from
          # the opencode flake instead of nixpkgs' 1.x
          inputs.opencode.overlays.default

          # v2.6.7 node_modules hashes: x86_64-linux recomputed from the
          # reproducible fixed-output build because upstream's is stale (as it
          # was for v2.4.3); aarch64 taken from upstream nix/hashes.json,
          # unverified on this machine.
          (
            final: _prev:
            let
              node_modules = final.callPackage "${inputs.opencode}/nix/node_modules.nix" {
                rev = "e78283a2217c8c7501c5b45a4687ab1781f8e8c2";
                hash = builtins.getAttr final.stdenv.hostPlatform.system {
                  "x86_64-linux" = "sha256-sEpEq1jjM71fbwWG5+zAj7if8V97k7hrPAZiTOAGBcA=";
                  "aarch64-linux" = "sha256-zZYSMR7HTl/EX+EDJX6lBzfBk0lmpsb5n1gPk0JSpMA=";
                  "aarch64-darwin" = "sha256-Vs4JefUyf0dAT846uo4h6xA59GecTnvgmDHGGRtVk3k=";
                };
              };
            in
            {
              opencode = final.callPackage "${inputs.opencode}/nix/opencode.nix" {
                inherit node_modules;
              };
            }
          )

          # openspec 2.x from upstream instead of nixpkgs' 1.x
          (final: _prev: {
            openspec = inputs.openspec.packages.${final.stdenv.hostPlatform.system}.default;
          })

          # Stable nixpkgs for packages not in unstable
          (final: _prev: {
            stable = import inputs.nixpkgs-stable {
              system = final.stdenv.hostPlatform.system;
              config.allowUnfree = true;
            };
          })

          # aggregateModules concatenates a kmodigest certificate for every
          # external module and dies when one ships none — evdi, pulled in by
          # the displaylink module, is built with a hand-written installPhase
          # that never runs Kbuild's modules_install, so it has no certificate.
          # Skip missing ones. Upstream: nixpkgs issues #575192 and #576406
          # (fixes merged as PR #575861 and commit 39c4b705). Drop this along
          # with the v4l2loopback override once the lock has those fixes.
          (_final: prev: {
            aggregateModules =
              modules:
              (prev.aggregateModules modules).overrideAttrs (old: {
                postBuild =
                  builtins.replaceStrings
                    [ "xargs -d'\\n' cat >> modules.cer" ]
                    [
                      "xargs -d'\\n' sh -c 'for f; do [ -e \"$f\" ] && cat \"$f\"; done' sh >> modules.cer"
                    ]
                    old.postBuild;
              });
          })

          # brscan4 does not set `passthru.saneBackendNames`, which nixpkgs 27.05
          # requires for packages in `hardware.sane.extraBackends` (the dll.conf
          # ships `brother4`). Drop this once upstream sets it.
          (_final: prev: {
            brscan4 = prev.brscan4.overrideAttrs (old: {
              passthru = (old.passthru or { }) // {
                saneBackendNames = [ "brother4" ];
              };
            });
          })

          # _1password-gui 8.12.42 aborts (SIGTRAP) once its crash reporter
          # reaches for chrome_crashpad_handler, which the package never
          # gives an rpath — so the handler dies loading libglib and the
          # app core-dumps a minute into every start. Upstream: nixpkgs
          # issue #576668. Drop once the lock has the fix.
          (_final: prev: {
            _1password-gui = prev._1password-gui.overrideAttrs (old: {
              postFixup = (old.postFixup or "") + ''
                patchelf --add-rpath ${prev.glib.out}/lib $out/share/1password/chrome_crashpad_handler
              '';
            });
          })

          # evdi's source pin lives in lib/pins.nix (nixpkgs' 1.15.1 fails
          # against linux 7.4 — see the entry). The override also drops
          # nixpkgs' conftest patch — upstream 3609befe adds the identical
          # KBUILD_MODNAME line, so keeping it would conflict. The only
          # library/ change since 1.15.1 is a NULL-guard (20acc2ce), so
          # libevdi.so stays ABI-compatible with the displaylink manager.
          # unsouled (linuxPackages_6_18) is unaffected: 6.18 still has the
          # header.
          (_final: prev: {
            linuxPackages_latest = prev.linuxPackages_latest.extend (
              _lpFinal: lpPrev: {
                evdi = lpPrev.evdi.overrideAttrs (_old: {
                  src = prev.fetchFromGitHub {
                    inherit (pins.evdi) owner repo rev;
                    hash = pins.evdi.hash;
                  };
                  patches = [ ];
                });
              }
            );
          })

          # calibre (read-aloud) and handy (dictation) link onnxruntime
          # unconditionally, and neither uses a GPU execution provider:
          # handy's transcription GPU path is transcribe-cpp's Vulkan
          # backend. But cudaSupport=true drags the full CUDA provider stack
          # into their closures, and onnxruntime 1.32's CUDA build fails
          # against CUDA 13.5 (no upstream fix at the lock; master is
          # identical). The CPU build in turn trips its own suite on an
          # OpenVINO EP test (1 of 17) neither consumer touches. Force the
          # plain CPU library for every host. Drop once the lock carries a
          # fix.
          (_final: prev: {
            onnxruntime =
              (prev.onnxruntime.override {
                cudaSupport = false;
                openvinoSupport = false;
              }).overrideAttrs
                (_old: {
                  doCheck = false;
                });
          })

        ];

        tags.definitions = [
          # Capability tags
          "capability:audio"
          "capability:bluetooth"
          "capability:camera"
          "capability:cuda"
          "capability:deploy"
          "capability:displaylink"
          "capability:filesystem:cifs"
          "capability:filesystem:envfs"
          "capability:filesystem:nfs"
          "capability:firmware"
          "capability:gaming-controller"
          "capability:graphics"
          "capability:graphics:nvidia"
          "capability:midi"
          "capability:performance"
          "capability:printing"
          "capability:scanning"
          "capability:thunderbolt"
          "capability:v4l2loopback"
          "capability:virtualization"
          "capability:virtualization:docker"
          "capability:virtualization:podman"
          "capability:virtualization:waydroid"

          # Core tags
          "core:base"
          "core:networking"
          "core:networking:dns"
          "core:networking:tailscale"
          "core:security"
          "core:security:passwordmanager"
          "core:security:secrets"
          "core:security:yubikey"
          "core:ssh"
          "core:tools"
          "core:tools:cloud-sync"
          "core:tools:nix"
          "core:tools:system"
          "core:tools:version-control"

          # Desktop tags
          "desktop"
          "desktop:compositors:hyprland"
          "desktop:compositors:mango"
          "desktop:compositors:niri"
          "desktop:flatpaks"
          "desktop:shells:custom"
          "desktop:shells:dux"
          "desktop:shells:noctalia"
          "desktop:theming"
          "desktop:theming:catppuccin"

          # Hardware model tags - imply common hardware features
          {
            "hardware:dell-xps-15-9520" = [
              "capability:audio"
              "capability:bluetooth"
              "capability:camera"
              "capability:graphics:nvidia"
              "capability:thunderbolt"
              "core:networking"
              "role:laptop"
            ];
          }
          {
            "hardware:system76-serval-ws" = [
              "capability:audio"
              "capability:bluetooth"
              "capability:camera"
              "capability:graphics:nvidia"
              "capability:thunderbolt"
              "core:networking"
              "role:laptop"
            ];
          }
          {
            "hardware:dell-pro-max-gb10" = [
              "core:networking"
            ];
          }

          # Host-specific tags
          "host:minimal"
          "host:blackflame"
          "host:unsouled"
          "host:wintersteel"

          # Location and networking tags
          "location:raeford"

          # Profile tags
          "profile:3d-printing"
          "profile:ai"
          "profile:cloud-infrastructure"
          "profile:database-development"
          "profile:email-management"
          "profile:gaming"
          "profile:jvm-development"
          "profile:media"
          "profile:music-notation"
          {
            "profile:programming" = [
              "core:tools:version-control"
            ];
          }
          "profile:team-collaboration"
          "profile:server"

          # Role tags
          "role:audio-production"
          "role:laptop"
          { "role:managed-endpoint" = [ "service:cloudflare-warp" ]; }
          "role:server"
          { "role:video-production" = [ "capability:v4l2loopback" ]; }
          "role:workstation"

          # Service tags
          "service:ai:image-generation"
          "service:ai:llm"
          "service:auto-upgrade"
          "service:cloudflare-warp"
          "service:gaming-streaming"

          # User identity
          "user:craig"
          "user:craig:personal"
          "user:craig:work"

        ];
      };
    };
}
