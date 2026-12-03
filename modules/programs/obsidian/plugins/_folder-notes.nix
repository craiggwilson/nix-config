{ pkgs, ... }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "obsidian-folder-notes";
  version = "1.8.28";

  src = pkgs.fetchurl {
    url = "https://github.com/LostPaul/obsidian-folder-notes/releases/download/1.8.28/main.js";
    hash = "sha256-M2xh+ZrKGcw48/reyWOLvJykgqeMdYKFz+6Nyf8OsyY=";
  };
  manifest = pkgs.fetchurl {
    url = "https://github.com/LostPaul/obsidian-folder-notes/releases/download/1.8.28/manifest.json";
    hash = "sha256-UBTOqXeLy4n4wHsrtMW+sH3NGdUswIIqx289TJZQTIk=";
  };
  css = pkgs.fetchurl {
    url = "https://github.com/LostPaul/obsidian-folder-notes/releases/download/1.8.28/styles.css";
    hash = "sha256-YpDT8fD0nRzRmewnUz0d+sHZpm3udxgD9yn63VBTI2k=";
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
