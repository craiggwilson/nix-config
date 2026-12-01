{
  config.substrate.modules.programs.skillshare = {
    tags = [ "profile:ai" ];

    homeManager =
      { config, pkgs, ... }:
      let
        # Vendored-skills dir inside the flake checkout — the path
        # skillshare writes installed skills to. The Nix side enumerates it
        # (see modules/ai/clients/skills/skillshare/default.nix).
        skillsPath = "${config.hdwlinux.flake}/modules/ai/clients/skills/skillshare";
      in
      {
        home.packages = [ pkgs.skillshare ];

        # Deliberately no `force`: if a config.yaml already exists outside
        # this flake, Home Manager fails activation and the user gets alerted
        # instead of having local changes silently replaced.
        xdg.configFile."skillshare/config.yaml" = {
          text = ''
            sources:
              skills: ${skillsPath}
            mode: merge
            targets: {}
          '';
        };
      };
  };
}
