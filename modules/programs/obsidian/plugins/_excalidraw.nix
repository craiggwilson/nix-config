{ pkgs, ... }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "obsidian-excalidraw-plugin";
  version = "2.29.4";

  src = pkgs.fetchurl {
    url = "https://github.com/zsviczian/obsidian-excalidraw-plugin/releases/download/2.29.4/main.js";
    hash = "sha256-3MA82YfQOLQI4ofDh8ASh0AGyJ8ZTPgiEYhCpz+qDdU=";
  };
  manifest = pkgs.fetchurl {
    url = "https://github.com/zsviczian/obsidian-excalidraw-plugin/releases/download/2.29.4/manifest.json";
    hash = "sha256-6jVScaYkIGYw4RYKqUc2X9ELB8+wMGC6OHUvOiPlQWE=";
  };
  css = pkgs.fetchurl {
    url = "https://github.com/zsviczian/obsidian-excalidraw-plugin/releases/download/2.29.4/styles.css";
    hash = "sha256-UBPtRTUMwDYHY1Jl8TNelvKKc87Jn70Ye9Gn2fe/Yho=";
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
