{
  config.substrate.modules.programs.opencode.critty = {
    tags = [ "profile:ai" ];

    homeManager =
      {
        lib,
        pkgs,
        ...
      }:
      {
        home.packages = [ pkgs.hdwlinux.critty ];

        # Install Critty's OpenCode command and supporting skills.
        home.activation.crittyOpenCode = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          run ${lib.getExe pkgs.hdwlinux.critty} install --user opencode --force
        '';
      };
  };
}
