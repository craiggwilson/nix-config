{
  substrate.packages.critty =
    {
      lib,
      pkgs,
      ...
    }:
    # Upstream requires Go 1.27.2; build from source to patch its embedded installer prompt.
    let
      version = "2.5.0";
    in
    pkgs.buildGo127Module {
      pname = "critty";
      inherit version;
      src = pkgs.fetchFromGitHub {
        owner = "crittylabs";
        repo = "critty";
        rev = "v${version}";
        hash = "sha256-wmIEBh8jmTQmt6h70aCFeIECDjJ1RyXFKAvMw0KDYU8=";
      };
      patches = [ ./critty-no-review-timeout.patch ];
      vendorHash = "sha256-3k3JSfpQwn+/pX59lkHbV8NNaLe4/ljYR3h0B9UjVAk=";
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
