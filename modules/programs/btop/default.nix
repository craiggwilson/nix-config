{
  config.substrate.modules.programs.btop = {
    tags = [ "core:tools:system" ];
    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.btop ];
    };
  };
}
