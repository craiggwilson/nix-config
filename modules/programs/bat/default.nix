{
  config.substrate.modules.programs.bat = {
    tags = [ "core:tools:system" ];

    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.bat ];
    };

    # The package is system-wide; only the config stays in home. This mirrors
    # the config file home-manager's programs.bat would generate.
    homeManager = {
      xdg.configFile."bat/config".text = "--theme='base16'\n";
    };
  };
}
