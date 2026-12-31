{
  # Windows OpenCode bundle: agentgateway + Keycloak only, generated from
  # the same sources the Linux Home Manager config uses, so the two never
  # drift. The zip holds no static opencode.json: install.ps1 merges just
  # the provider and plugin entries into whatever config already exists.
  #   nix run .#opencode-windows   # copy the zip to ~/Downloads (or $1)
  #   nix build .#opencode-windows # zip under result/share/opencode-windows/
  # The discovery plugin files come from
  # modules/programs/opencode/agentgateway-discovery/ and the provider /
  # Keycloak data from lib/; only README.md is Windows-only.
  substrate.publish.packages.opencode-windows =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
      agentgateway = import ../lib/agentgateway.nix;
      keycloak = import ../lib/opencode-keycloak.nix;
      discoverySrc = ../modules/programs/opencode/agentgateway-discovery;

      # Same rule as modules/programs/opencode/default.nix: prefer the
      # completions SDK package when the endpoint accepts it.
      formatPackages = {
        anthropic = "@opencode/ai/providers/anthropic-compatible";
        completions = "@opencode/ai/providers/openai-compatible";
        gemini = "@opencode/ai/providers/google";
        responses = "@opencode/ai/providers/openai-compatible/responses";
      };
      providerPackage =
        formatPackages.${
          if lib.elem "completions" agentgateway.formats then "completions" else lib.head agentgateway.formats
        };

      # Same transform as modules/programs/opencode/agentgateway-discovery.nix.
      providerGroups = map (
        g:
        {
          inherit (g) id name;
          clientFormat = g.format;
        }
        // lib.optionalAttrs ((g.ownedBy or null) != null) { inherit (g) ownedBy; }
        // lib.optionalAttrs ((g.modelIdPrefix or null) != null) { inherit (g) modelIdPrefix; }
      ) agentgateway.groups;

      keycloakPlugin = {
        # OpenCode fetches the pinned npm package itself; the Linux build
        # instead uses the local copy in opencode-keycloak-auth.
        package = "opencode-keycloak-auth@${pins.opencode-keycloak-auth.version}";
        options = keycloak;
      };
      discoveryPlugin = {
        # Relative to the config file, so the bundle is identical on every
        # machine; configured local plugins must be directories.
        package = "./plugins/agentgateway-discovery";
        options = {
          authIntegration = keycloak.providerId;
          inherit providerGroups;
        };
      };
      agentgatewayProvider = {
        name = agentgateway.displayName;
        package = providerPackage;
        settings.baseURL = agentgateway.baseURL;
      };

      installPs1 = pkgs.replaceVars ./opencode-windows/install.ps1.in {
        keycloakPlugin = builtins.toJSON keycloakPlugin;
        discoveryPlugin = builtins.toJSON discoveryPlugin;
        agentgatewayProvider = builtins.toJSON agentgatewayProvider;
        defaultModel = "agentgateway-virtual/balanced";
        providerId = keycloak.providerId;
      };

      zip = pkgs.runCommand "opencode-agentgateway-keycloak-windows.zip" {
        nativeBuildInputs = [ pkgs.zip ];
      } ''
        stage=$TMPDIR/stage
        mkdir -p $stage/plugins/agentgateway-discovery
        cp ${installPs1} $stage/install.ps1
        cp ${./opencode-windows/README.md} $stage/README.md
        cp ${discoverySrc}/server.js ${discoverySrc}/auth.js ${discoverySrc}/model.js ${discoverySrc}/package.json \
          $stage/plugins/agentgateway-discovery/
        (cd $stage && zip -r -q "$out" .)
      '';

      runner = pkgs.writeShellApplication {
        name = "opencode-windows";
        runtimeInputs = [ pkgs.coreutils ];
        text = ''
          dest="''${1:-$HOME/Downloads/opencode-agentgateway-keycloak-windows.zip}"
          mkdir -p "$(dirname "$dest")"
          cp ${zip} "$dest"
          echo "Wrote $dest"
          echo "Send it to the Windows machine, unzip, run .\\install.ps1, then: opencode auth login ${keycloak.providerId}"
        '';
      };
    in
    pkgs.stdenvNoCC.mkDerivation {
      pname = "opencode-windows";
      version = "1.0.0";

      dontUnpack = true;

      installPhase = ''
        install -Dm444 ${zip} $out/share/opencode-windows/opencode-agentgateway-keycloak-windows.zip
        install -Dm755 ${runner}/bin/opencode-windows $out/bin/opencode-windows
      '';

      meta = {
        description = "Windows OpenCode bundle for agentgateway + Keycloak";
        mainProgram = "opencode-windows";
        platforms = lib.platforms.all;
      };
    };
}
