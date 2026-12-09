{
  config.substrate.modules.services.envfs = {
    tags = [ "capability:filesystem:envfs" ];

    nixos =
      { pkgs, ... }:
      {
        # Provides /usr/bin and /bin via FUSE, resolving executables based on
        # the calling process's PATH. Required for shebangs (e.g. #!/usr/bin/env)
        # to work in direnv-managed shells without a full FHS environment.
        services.envfs.enable = true;

        # Fallback for processes whose PATH resolves nothing (e.g. Bazel actions
        # with PATH=/bin:/usr/bin, like aspect_rules_js lifecycle hooks).
        services.envfs.extraFallbackPathCommands = ''
          for pkg in ${pkgs.bash} ${pkgs.coreutils} ${pkgs.findutils} ${pkgs.gawk} ${pkgs.gnugrep} ${pkgs.gnused} ${pkgs.gnutar} ${pkgs.gzip} ${pkgs.which}; do
            for f in $pkg/bin/*; do ln -sf "$f" "$out/$(basename "$f")"; done
          done
        '';
      };
  };
}
