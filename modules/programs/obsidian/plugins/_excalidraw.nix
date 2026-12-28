{ pkgs, ... }:
let
  pins = import ../../../../lib/pins.nix;
  pin = pins.obsidian-plugins.excalidraw;
  release =
    file: "https://github.com/${pin.owner}/${pin.repo}/releases/download/${pin.version}/${file}";
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "obsidian-excalidraw-plugin";
  inherit (pin) version;

  src = pkgs.fetchurl {
    url = release "main.js";
    hash = pin.hashes.main;
  };
  manifest = pkgs.fetchurl {
    url = release "manifest.json";
    hash = pin.hashes.manifest;
  };
  css = pkgs.fetchurl {
    url = release "styles.css";
    hash = pin.hashes.css;
  };

  unpackPhase = "true";

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp $src $out/main.js
    cp $manifest $out/manifest.json
    cp $css $out/styles.css
    runHook postInstall
  '';
}
