{
  config.substrate.modules.programs.procs = {
    tags = [ "core:tools:system" ];
    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.procs ];
    };
  };
}
