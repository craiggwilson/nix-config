_:
let
  hostname = "wintersteel";
  diskoConfig = import ./_disko.nix;
in
{
  substrate.hosts.${hostname} = {
    # The GB10 is an ARM64 Grace Blackwell system, not an x86_64 PC.
    system = "aarch64-linux";
    nixpkgsConfig = {
      allowUnfree = true;
      cudaCapabilities = [
        "12.0"
        "12.1"
      ];
      cudaSupport = true;
    };
    users = [ "craig@server" ];
    tags = [
      "host:${hostname}"
      "capability:cuda"
      "core:base"
      "core:networking:tailscale"
      "hardware:dell-pro-max-gb10"
      "location:raeford"
      "role:server"
      "service:ai:llm"
    ];
  };

  substrate.modules.hosts.${hostname} = {
    tags = [ "host:${hostname}" ];

    nixos =
      { lib, ... }:
      {
        imports = [ diskoConfig ];

        # Substrate supplies the package set with the same CUDA settings above;
        # hide the DGX module's duplicate nixpkgs.config definitions from NixOS's
        # externally-created-package-set assertion.
        nixpkgs.config = lib.mkForce { };

        hdwlinux.theme.system = "none";

        # Home Manager renamed this mode from `sdSwitch` to `sd-switch`.
        home-manager.users.craig.systemd.user.startServices = lib.mkForce "sd-switch";
        # The inference servers are intentionally reachable from both the Ethernet LAN and tailnet.
        hdwlinux.services.llama-cpp.host = "0.0.0.0";
        hdwlinux.services.ninfer.host = "0.0.0.0";
        # One on-demand router (llama-swap, default port 9291) fronts the
        # ninfer/basalt/llama-cpp engines; it switches the standalone
        # per-engine services above off, and must stay LAN-reachable for the
        # Synology gateway.
        hdwlinux.ai.llm.router = "llama-swap";
        hdwlinux.services.llama-swap.host = "0.0.0.0";
        # Basalt's DNS-rebinding protection rejects forwarded Host headers it
        # does not recognise; name the ways clients reach the router. If
        # wintersteel ever rejoins the tailnet, add its tailnet name/IP here.
        hdwlinux.services.llama-swap.basaltAllowedHosts = [
          "wintersteel.raeford.wilsonfamilyhq.com"
          "192.168.100.51"
        ];
        services.openssh.settings.PermitRootLogin = "no";
        system.stateVersion = "26.05";
      };
  };
}
