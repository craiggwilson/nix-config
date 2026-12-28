{
  substrate.packages.critty =
    {
      lib,
      pkgs,
      ...
    }:
    # Upstream requires Go 1.27.2; build from source to patch its embedded installer prompt.
    let
      pins = import ../lib/pins.nix;
      version = pins.critty.version;
    in
    pkgs.buildGo127Module {
      pname = "critty";
      inherit version;
      src = pkgs.fetchFromGitHub {
        inherit (pins.critty)
          owner
          repo
          rev
          hash
          ;
      };
      patches = [ ./critty-no-review-timeout.patch ];
      vendorHash = "sha256-FB+10LPAt1nfDHPkmFyL0FjUvYarXKJJeB2GeNeSuZ0=";
      subPackages = [ "cmd/critty" ];
      ldflags = [ "-X github.com/crittylabs/critty/internal/cli.version=${version}" ];

      meta = {
        description = "Terminal UI for reviewing code changes and documents with coding agents";
        homepage = "https://github.com/crittylabs/critty";
        license = lib.licenses.mit;
        mainProgram = "critty";
        platforms = [
          "aarch64-darwin"
          "aarch64-linux"
          "x86_64-darwin"
          "x86_64-linux"
        ];
      };
    };
}
