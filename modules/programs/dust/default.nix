{
  config.substrate.modules.programs.dust = {
    tags = [ "core:tools:system" ];
    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.dust ];
    };
  };
}
