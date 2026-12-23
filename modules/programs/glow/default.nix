{
  config.substrate.modules.programs.glow = {
    tags = [ "core:tools:system" ];
    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.glow ];
    };
  };
}
