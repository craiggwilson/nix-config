{
  config.substrate.modules.programs.zoxide = {
    tags = [ "core:tools:system" ];

    homeManager =
      { config, ... }:
      {
        programs.zoxide = {
          enable = true;
          enableBashIntegration = config.programs.bash.enable;
          enableZshIntegration = config.programs.zsh.enable;
        };
      };
  };
}
