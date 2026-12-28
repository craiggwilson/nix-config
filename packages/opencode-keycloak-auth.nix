_: {
  substrate.packages.opencode-keycloak-auth =
    { pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
    in
    pkgs.stdenvNoCC.mkDerivation {
      pname = "opencode-keycloak-auth";
      version = pins.opencode-keycloak-auth.version;

      src = pkgs.fetchurl {
        inherit (pins.opencode-keycloak-auth) url hash;
      };

      installPhase = ''
        pluginDir=$out/lib/node_modules/opencode-keycloak-auth
        mkdir -p "$pluginDir"
        cp -R ./* "$pluginDir/"
      '';

      meta = {
        description = "OpenCode Keycloak OAuth plugin (vanilla npm 1.0.0, unpatched)";
        homepage = "https://www.npmjs.com/package/opencode-keycloak-auth";
        license = pkgs.lib.licenses.mit;
        platforms = pkgs.lib.platforms.unix;
      };
    };
}
