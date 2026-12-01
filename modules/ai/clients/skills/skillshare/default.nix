{
  config.substrate.modules.ai.clients.skills.skillshare = {
    tags = [ "profile:ai" ];

    homeManager =
      { lib, ... }:
      let
        # Subdirectories of this skillshare dir that contain a SKILL.md.
        # Vendored skills land here via `skillshare install`; directories
        # without a SKILL.md (group folders from `--into`, dotfiles, `agents/`)
        # are skipped.
        skills =
          lib.filterAttrs
            (
              name: type:
              type == "directory"
              && !lib.hasPrefix "." name
              && builtins.pathExists "${./.}/${name}/SKILL.md"
            )
            (builtins.readDir ./.);
      in
      {
        hdwlinux.ai.clients.skills = lib.mapAttrs'
          (name: _type: lib.nameValuePair name ./${name})
          skills;
      };
  };
}
