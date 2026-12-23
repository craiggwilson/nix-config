{
  config.substrate.modules.programs.jq = {
    tags = [ "core:tools:system" ];
    nixos = { pkgs, ... }: {
      environment.systemPackages = [ pkgs.jq ];
    };
  };
}
