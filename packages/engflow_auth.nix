{
  substrate.packages.engflow_auth =
    {
      pkgs,
      ...
    }:

    pkgs.buildGoModule {
      name = "engflow_auth";

      src = builtins.fetchGit {
        url = "ssh://git@github.com/EngFlow/auth.git";
        ref = "v0.0.15";
        rev = "adfaa177db400dfc2f686800e653bfa488545a4b";
      };

      vendorHash = "sha256-lub4IVkSLhy5qkxgjINKb+Xmq8SYPxJaHa3acukPwNE=";

      subPackages = [ "./cmd/engflow_auth" ];

      meta = {
        mainProgram = "engflow_auth";
        description = "Engflow Auth - automatically obtain and securely store EngFlow authentication credentials";
        homepage = "https://github.com/EngFlow/auth";
      };
    };
}
