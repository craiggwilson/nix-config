{ inputs, ... }:
{
  config.substrate.modules.nix = {
    tags = [ "core:base" ];
    nixos =
      {
        config,
        lib,
        pkgs,
        hasTag,
        ...
      }:
      let
        cfg = config.hdwlinux.nix;
      in
      {
        options.hdwlinux.nix = {
          package = lib.mkOption {
            description = "Which nix package to use.";
            type = lib.types.package;
            default = pkgs.nixVersions.latest;
          };

          extra-substituters = lib.mkOption {
            description = "Extra substituters to configure (URL -> public key).";
            type = lib.types.attrsOf lib.types.str;
            # In nix.settings (trusted system config), not flake nixConfig:
            # the latter prompts untrusted clients on every panix deploy.
            default = {
              "https://vicinae.cachix.org" = "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc=";
              "https://mihakrumpestar.cachix.org" = "mihakrumpestar.cachix.org-1:7mKgpsk+9+iJcaT5DwvUtMxlJS+1GH/dlYhzoFkefJg=";
              "https://noctalia.cachix.org" = "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4=";
              "https://nix-cache.duxlabs.dev" = "dux-1:lrBykuzHKu9F6WsCbK83C9/uOrfqUY1kflRZtrUcMF0=";
            };
          };
        };

        config = {
          environment.systemPackages = with pkgs; [
            cacert
            nixfmt
            nix-prefetch-git
          ];

          environment.variables = {
            NIXPKGS_ALLOW_UNFREE = "1";
          };

          nixpkgs.flake = {
            setNixPath = true;
            setFlakeRegistry = true;
          };

          programs.nix-ld.enable = true;

          system = {
            activationScripts.diff = ''
              if [[ -e /run/current-system ]]; then
                ${pkgs.nix}/bin/nix store diff-closures /run/current-system "$systemConfig"
              fi
            '';

            switch.enable = true;

            autoUpgrade = lib.mkIf (hasTag "service:auto-upgrade") {
              enable = true;
              flake = config.hdwlinux.flake;
              allowReboot = false;
              dates = "Fri *-*-* 02:00:00";
              flags = [
                "-L"
                "--commit-lock-file"
              ];
            };
          };

          boot.tmp.useTmpfs = true;
          systemd = {
            shutdownRamfs.enable = false;
            services.nix-daemon = {
              environment.TMPDIR = "/var/tmp";
            };
          };
          users.users.root.hashedPassword = "*";

          nix = {
            inherit (cfg) package;

            channel.enable = false;

            registry = {
              nixpkgs.flake = inputs.nixpkgs;
              stable.flake = inputs.nixpkgs-stable;
              unstable.flake = inputs.nixpkgs;
              hdwlinux.to = {
                type = "path";
                path = config.hdwlinux.flake;
              };
            };

            settings = {
              experimental-features = [
                "nix-command"
                "flakes"
                "pipe-operators"
              ];
              http-connections = 50;
              warn-dirty = false;
              log-lines = 50;
              sandbox = true;
              auto-optimise-store = true;
              trusted-users = [
                "root"
                "@wheel"
              ];
              allowed-users = [
                "root"
                "@wheel"
              ];
              keep-outputs = true;
              keep-derivations = true;
              download-buffer-size = 1073741824; # 1 GiB
              substituters = [
                "https://cache.nixos.org"
                "https://nix-community.cachix.org"
                "https://cache.nixos-cuda.org"
              ]
              ++ (lib.mapAttrsToList (name: _: name) cfg.extra-substituters);

              trusted-public-keys = [
                "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
                "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
                "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
              ]
              ++ (lib.mapAttrsToList (_: value: value) cfg.extra-substituters);
            };

            gc = {
              automatic = true;
              dates = "weekly";
              options = "--delete-older-than 30d";
            };
          };
        };
      };
  };
}
