{
  substrate.packages.herdr-web-browser =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
    in
    pkgs.rustPlatform.buildRustPackage (finalAttrs: {
      pname = "herdr-web-browser";
      version = pins.herdr-web-browser.version;

      src = pkgs.fetchFromGitHub {
        inherit (pins.herdr-web-browser)
          owner
          repo
          rev
          hash
          ;
      };

      cargoHash = "sha256-qDQcLxiWYYXUaWQSF8X6XAryFioBSBqOWtymnGzF3go=";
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
