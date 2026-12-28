{
  substrate.packages.maskedemail-cli =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
    in
    pkgs.buildGoModule rec {
      pname = "maskedemail-cli";
      version = pins.maskedemail-cli.version;

      src = pkgs.fetchFromGitHub {
        inherit (pins.maskedemail-cli)
          owner
          repo
          rev
          hash
          ;
      };

      vendorHash = "sha256-q6DbxF9C0gq9wTDyrZxuED3o4KG1nR9McEavRhEtwYs=";

      ldflags = [
        "-s"
        "-w"
        "-X main.buildVersion=${version}"
        "-X main.buildCommit=${src.rev}"
      ];

      env.CGO_ENABLED = "0";

      meta = {
        description = "CLI to create Fastmail Masked Emails";
        homepage = "https://github.com/dvcrn/maskedemail-cli";
        mainProgram = "maskedemail-cli";
        platforms = lib.platforms.linux ++ lib.platforms.darwin;
      };
    };
}
