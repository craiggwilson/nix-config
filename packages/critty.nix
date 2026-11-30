{
  substrate.packages.critty =
    {
      lib,
      pkgs,
      ...
    }:
    # Upstream requires Go 1.27.2; build from source to patch its embedded installer prompt.
    let
      version = "1.11.2";
    in
    pkgs.buildGo127Module {
      pname = "critty";
      inherit version;
      src = pkgs.fetchFromGitHub {
        owner = "crittylabs";
        repo = "critty";
        rev = "v${version}";
        hash = "sha256-AIZXT8ltWYOt9NFPA/xGSVivdhDFfky5ijU0rPy8jRM=";
      };
      patches = [ ./critty-no-review-timeout.patch ];
      vendorHash = "sha256-qco2HgiYOkNhLJSmb0bX2lOW6zYWuAxtGLdfZsbNXsM=";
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
