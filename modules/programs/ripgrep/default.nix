{
  config.substrate.modules.programs.ripgrep = {
    tags = [ "core:tools:system" ];

    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.ripgrep ];
    };

    homeManager = {
      programs.ripgrep = {
        enable = true;
        # The package is system-wide; keep the args file and RIPGREP_CONFIG_PATH in home.
        package = null;
        arguments = [
          "--max-columns=150"
          "--max-columns-preview"
          "--smart-case"
        ];
      };
    };
  };
}
