{
  config.substrate.modules.services.openssh = {
    tags = [ "core:ssh" ];
    nixos = {
      services.openssh = {
        enable = true;
        settings = {
          X11Forwarding = false;
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          # PQ-first KEX; '^' prepends so default fallbacks stay for legacy clients
          KexAlgorithms = [ "^mlkem768x25519-sha256" ];
        };
      };
    };
  };
}
