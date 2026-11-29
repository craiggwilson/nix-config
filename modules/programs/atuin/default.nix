{
  config.substrate.modules.programs.atuin = {
    tags = [ "profile:programming" ];

    homeManager =
      {
        config,
        hasTag,
        lib,
        pkgs,
        ...
      }:
      {
        programs.atuin = {
          enable = true;
          enableBashIntegration = config.programs.bash.enable;
          enableZshIntegration = config.programs.zsh.enable;
          flags = [ "--disable-up-arrow" ];
          settings = {
            auto_sync = false;
            bind_ai_resume = false;
            threads.enabled = true;
          };
          daemon.enable = true;
        };

        hdwlinux.ai.clients.mcpServers.atuin.stdio = lib.mkIf (hasTag "profile:ai") {
          command = lib.getExe pkgs.atuin;
          args = [ "mcp" ];
        };
      };
  };
}
