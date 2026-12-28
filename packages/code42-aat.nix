{
  substrate.packages.code42-aat =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
    in
    pkgs.stdenv.mkDerivation rec {
      version = pins.code42-aat.version;
      name = "code42-aat";
      src = pkgs.fetchurl {
        url = pins.code42-aat.url;
        sha256 = pins.code42-aat.hash;
      };
      sourceRoot = "opt/code42-aat";

      unpackCmd = ''
        dpkg-deb -x "${src}" .
      '';

      nativeBuildInputs = [
        pkgs.autoPatchelfHook
      ];

      buildInputs = [
        pkgs.stdenv.cc.cc.lib
        pkgs.curl
        pkgs.dpkg
        pkgs.libuuid
      ];

      installPhase = ''
        runHook preInstall
        cp -r . $out
        runHook postInstall
      '';

      meta = with lib; {
        description = "Code42 AAT";
        homepage = "http://www.code42.com/";
        license = licenses.unfree;
        platforms = platforms.linux;
        mainProgram = "code42-aat";
      };
    };
}
