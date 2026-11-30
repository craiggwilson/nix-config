{
  substrate.packages.herdr-web-browser =
    { lib, pkgs, ... }:
    pkgs.rustPlatform.buildRustPackage (finalAttrs: {
      pname = "herdr-web-browser";
      version = "1.6.0";

      src = pkgs.fetchFromGitHub {
        owner = "MattJColes";
        repo = "herdr-web-browser";
        rev = "3576c6ceed5806a6af4ae6179e29ef6519653064";
        hash = "sha256-YZjxm6Ei40jkrUiZIOB4+8h5d8hAMjdGXwSgVHdWcMY=";
      };

      cargoHash = "sha256-d6S8EGXrXXVYqZ8gcwKpWnZ2PrBIStjuDZZPbqiUaPA=";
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
