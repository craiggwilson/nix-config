{
  substrate.packages.mongo-orchestration =
    { pkgs, ... }:
    let
      inherit (pkgs) python3Packages;
      pins = import ../lib/pins.nix;
    in
    python3Packages.buildPythonApplication rec {
      pname = "mongo-orchestration";
      version = pins.mongo-orchestration.version;
      pyproject = true;

      src = pkgs.fetchFromGitHub {
        inherit (pins.mongo-orchestration) owner repo rev;
        sha256 = pins.mongo-orchestration.hash;
      };

      build-system = [
        python3Packages.setuptools
        python3Packages.hatchling
      ];

      dependencies = [
        python3Packages.bottle
        python3Packages.cheroot
        python3Packages.pymongo
        python3Packages.requests
      ];

      meta = {
        mainProgram = pname;
        description = "Mongo Orchestration REST API for MongoDB configurations";
        homepage = "https://github.com/mongodb-labs/mongo-orchestration";
      };
    };
}
