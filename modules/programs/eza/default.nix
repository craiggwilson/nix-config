{
  config.substrate.modules.programs.eza = {
    tags = [ "core:tools:system" ];

    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.eza ];
    };

    homeManager = {
      programs.eza = {
        enable = true;
        # The package is system-wide; keep the aliases and icon setting in home.
        package = null;
        # Carries over the old lsd config (icons.when = "auto").
        icons = "auto";
        # Show each file's Git status in the long view (ll, lla, llt).
        git = true;
        # Directories sort before files in every listing.
        extraOptions = [ "--group-directories-first" ];
      };

      # home-manager's eza aliases cover ls/ll/la/lt/lla but not llt, which
      # the old lsd integration had.
      programs.bash.shellAliases.llt = "eza -l --tree";
      programs.zsh.shellAliases.llt = "eza -l --tree";
    };
  };
}
