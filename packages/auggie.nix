{
  substrate.packages.auggie =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
      name = "auggie";
    in
    pkgs.stdenv.mkDerivation {
      inherit name;
      version = pins.auggie.version;

      src = pkgs.fetchurl {
        inherit (pins.auggie) url hash;
      };

      sourceRoot = "package";

      nativeBuildInputs = [ pkgs.makeBinaryWrapper ];

      installPhase = ''
        runHook preInstall
        mkdir -p $out/bin $out/share/${name}
        cp -r . $out/share/${name}
        makeWrapper ${pkgs.nodejs}/bin/node $out/bin/auggie \
          --add-flags $out/share/${name}/auggie-v2.mjs
        runHook postInstall
      '';

      meta = {
        description = "AI agent that brings the power of Augment's agent and context engine into your terminal";
        homepage = "https://docs.augmentcode.com/cli";
        license = lib.licenses.unfree;
        platforms = lib.platforms.all;
        mainProgram = "auggie";
      };
    };
}
