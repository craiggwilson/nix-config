{
  config.substrate.modules.programs.viddy = {
    tags = [ "core:tools:system" ];
    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.viddy ];
    };
  };
}
