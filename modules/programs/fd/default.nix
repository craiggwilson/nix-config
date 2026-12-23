{
  config.substrate.modules.programs.fd = {
    tags = [ "core:tools:system" ];
    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.fd ];
    };
  };
}
