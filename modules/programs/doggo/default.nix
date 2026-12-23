{
  config.substrate.modules.programs.doggo = {
    tags = [ "core:tools:system" ];
    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.doggo ];
    };
  };
}
