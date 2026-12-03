{ pkgs, ... }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "obsidian-terminal";
  version = "3.30.0";

  src = pkgs.fetchurl {
    url = "https://github.com/polyipseity/obsidian-terminal/releases/download/3.30.0/main.js";
    hash = "sha256-3BFOtIi5WIz7SuWhI5wHEc5xpZU8w2cSI3/E08C5I8A=";
  };
  manifest = pkgs.fetchurl {
    url = "https://github.com/polyipseity/obsidian-terminal/releases/download/3.30.0/manifest.json";
    hash = "sha256-CwbrdU/L2roaK6S93ECE+KO037DUwuBQwu6W4ao4SMU=";
  };
  css = pkgs.fetchurl {
    url = "https://github.com/polyipseity/obsidian-terminal/releases/download/3.30.0/styles.css";
    hash = "sha256-PEZvjn6pF0fikVijZL83Tk6tAtFBh3xk8scV+n1JegY=";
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
