{
  substrate.packages.evergreen =
    { pkgs, ... }:
    pkgs.buildGoModule {
      name = "evergreen";

      src = pkgs.fetchFromGitHub {
        owner = "evergreen-ci";
        repo = "evergreen";
        rev = "1468bc8fecc80d8345bcf8c5032513e244a779ef";
        sha256 = "sha256-wbvjZvEhcM66388aFcIOSg+EI3LKqIADbP6hghairFc=";
      };

      subPackages = [ "cmd/evergreen" ];

      proxyVendor = true;
      vendorHash = "sha256-8LsEVYPaO9PcCGdKm9phIZUXU6kxYqhRY8ukhHUiLaU=";

      meta = {
        mainProgram = "evergreen";
        description = "Evergreen - MongoDB Continuous Integration Platform";
        homepage = "https://github.com/evergreen-ci/evergreen";
      };
    };
}
