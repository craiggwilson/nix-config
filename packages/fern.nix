{
  substrate.packages.fern =
    {
      pkgs,
      ...
    }:

    pkgs.buildGoModule {
      name = "fern";

      src = builtins.fetchGit {
        url = "ssh://git@github.com/10gen/fern";
        ref = "v2.45.2";
        rev = "f638e96f05e65de0114199bb3e2baccc77bc4cdc";
      };

      vendorHash = "sha256-B9kRQMR6X5NbykYZokJhtI/hOXi04OfQI2IOIbJp+mw=";

      subPackages = [ "." ];

      meta = {
        mainProgram = "fern";
        description = "Fern - Build and run services within a multi-process ecosystem.";
        homepage = "https://github.com/10gen/fern";
      };
    };
}
