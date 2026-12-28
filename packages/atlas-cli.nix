{
  substrate.packages.atlas-cli =
    { pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
    in
    pkgs.stdenv.mkDerivation {
      name = "atlas-cli";
      version = pins.atlas-cli.version;

      src = pkgs.fetchzip {
        inherit (pins.atlas-cli) url hash;
      };

      installPhase = ''
        mkdir -p $out/bin
        cp $src/bin/atlas $out/bin/atlas
      '';

      meta = {
        mainProgram = "atlas";
        description = "MongoDB Atlas CLI";
        platforms = [ "x86_64-linux" ];
      };
    };
}
