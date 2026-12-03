{
  substrate.packages.herdr-web-browser =
    { lib, pkgs, ... }:
    pkgs.rustPlatform.buildRustPackage (finalAttrs: {
      pname = "herdr-web-browser";
      version = "1.6.2";

      src = pkgs.fetchFromGitHub {
        owner = "MattJColes";
        repo = "herdr-web-browser";
        rev = "b417e0b7e03cf0a80a52f25740d8bc5a8605cf8b";
        hash = "sha256-Q0cew7QyczngEKPPC1jW9Z9p2o6j3jvqA2SYXudO/vs=";
      };

      cargoHash = "sha256-pDRqsMOQtuU72J0xeMdVzSpPSaF2a/3lKcvYAk3AJkQ=";
      nativeBuildInputs = [ pkgs.makeWrapper ];

      postInstall = ''
        mkdir -p "$out/share/herdr-web-browser"
        cp -R "${finalAttrs.src}/desktop" "$out/share/herdr-web-browser/"
        cp -R "${finalAttrs.src}/extension" "$out/share/herdr-web-browser/"
        install -Dm644 "${finalAttrs.src}/LICENSE" "$out/share/licenses/herdr-web-browser/LICENSE"
        wrapProgram "$out/bin/herdr-web-browser" \
          --set HERDR_PLUGIN_ROOT "$out/share/herdr-web-browser"
      '';

      meta = {
        description = "A browser beside Herdr agent sessions";
        homepage = "https://github.com/MattJColes/herdr-web-browser";
        license = lib.licenses.mit;
        mainProgram = "herdr-web-browser";
        platforms = lib.platforms.linux;
      };
    });
}
