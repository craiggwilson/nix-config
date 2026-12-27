{ inputs, ... }:
let
  hostname = "blackflame";
  diskoConfig = import ./_disko.nix;
in
{
  substrate.hosts.${hostname} = {
    system = "x86_64-linux";
    nixpkgsConfig = {
      # Fermion Community License 1.1 (fermion-research) and NVIDIA cuBLAS are
      # not OSI-free; both are used here under their personal-use terms.
      allowUnfree = true;
      # CUDA builds for LLM hosting (Neutrino-2 via fermion). Safe at the
      # Dec-26 lock: opencv's CUDA build is fixed upstream (0e302ec8), and
      # the onnxruntime overlay keeps calibre/handy on CPU ORT regardless
      # (neither uses a GPU execution provider). The NVIDIA driver comes
      # from the hardware:system76-serval-ws tag implications
      # (capability:graphics:nvidia), independent of this flag.
      cudaSupport = true;
    };
    users = [ "craig@personal" ];
    tags = [
      "host:${hostname}"
      "capability:cuda"
      "capability:deploy"
      "capability:displaylink"
      "capability:gaming-controller"
      "capability:firmware"
      "capability:performance"
      "capability:printing"
      "capability:scanning"
      "capability:virtualization:podman"
      "core:base"
      "core:networking:dns"
      "core:ssh"
      "hardware:system76-serval-ws"
      "location:raeford"
      "role:audio-production"
      "role:video-production"
      "role:workstation"
      "service:ai:fermion"
    ];
  };

  substrate.modules.hosts.${hostname} = {
    tags = [ "host:${hostname}" ];

    nixos =
      { config, ... }:
      {
        imports = [
          inputs.disko.nixosModules.disko
          diskoConfig
        ];

        secretspec.entries = {
          nextDnsBlockedProfile = {
            description = "NextDNS profile id for the malware-blocking configuration.";
            ref = {
              vault = "Craig";
              item = "NextDNS";
              field = "blocked-profile";
            };
            file = { };
          };
          nextDnsUnblockedProfile = {
            description = "NextDNS profile id for the unblocked configuration.";
            ref = {
              vault = "Craig";
              item = "NextDNS";
              field = "unblocked-profile";
            };
            file = { };
          };
        };
        hdwlinux.networking.dns.providers = [
          {
            nextdns = {
              name = "nextdns-blocked";
              secretPath = config.secretspec.entries.nextDnsBlockedProfile.file.path;
            };
          }
          {
            nextdns = {
              name = "nextdns-unblocked";
              secretPath = config.secretspec.entries.nextDnsUnblockedProfile.file.path;
            };
          }
          { cloudflare.name = "cloudflare"; }
        ];

        # The built-in mic picks up the laptop fan; expose a noise-suppressed
        # virtual source for the voice client while leaving the raw mic intact.
        hdwlinux.hardware.audio.noiseSuppression = {
          enable = true;
          mics = [ "alsa_input.pci-0000_00_1f.3.analog-stereo" ];
        };

        hdwlinux.theme.system = "catppuccin";
        system.stateVersion = "23.05";
      };
  };
}
