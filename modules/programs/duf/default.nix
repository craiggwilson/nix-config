{
  config.substrate.modules.programs.duf = {
    tags = [ "core:tools:system" ];
    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.duf ];
    };
  };
}
