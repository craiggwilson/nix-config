{
  config.substrate.modules.programs.narratrix = {
    tags = [
      "profile:gaming"
      "desktop"
    ];

    homeManager =
      { pkgs, ... }:
      {
        home.packages = [ pkgs.hdwlinux.narratrix ];
      };
  };
}
