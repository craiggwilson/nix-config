{
  config.substrate.modules.programs.slack = {
    tags = [
      "desktop"
      "profile:team-collaboration"
    ];

    homeManager =
      { pkgs, ... }:
      {
        home.packages = [
          pkgs.slack
          pkgs.hdwlinux.slackcli
        ];
      };
  };

  config.substrate.modules.ai.clients.skills.slackcli = {
    tags = [
      "profile:ai"
      "profile:team-collaboration"
    ];

    homeManager = {
      hdwlinux.ai.clients.skills.slackcli = ./skill;
    };
  };
}
