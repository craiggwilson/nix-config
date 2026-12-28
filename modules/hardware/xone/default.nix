{
  config.substrate.modules.hardware.xone = {
    tags = [ "capability:gaming-controller" ];

    nixos =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        pins = import ../../../lib/pins.nix;
        # nixpkgs still ships the 0.5.8 that fails against Linux 7.4 — the
        # 0.6.2 source pin lives in lib/pins.nix (see the entry for why).
        xone = config.boot.kernelPackages.xone.overrideAttrs (_old: {
          version = pins.xone.version;
          src = pkgs.fetchFromGitHub {
            inherit (pins.xone) owner repo tag;
            hash = pins.xone.hash;
          };
        });
      in
      {
        # The nixpkgs hardware.xone module would pull the broken 0.5.8 out of
        # boot.kernelPackages, so enable it is left off and its effects are
        # replicated here with the fixed package.
        boot = {
          blacklistedKernelModules = [
            "xpad"
            "mt76x2u"
          ];
          extraModulePackages = [ xone ];
        };
        hardware.firmware = [ pkgs.xone-dongle-firmware ];
        hardware.xpad-noone.enable = lib.mkDefault true;
      };
  };
}
