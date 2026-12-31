{
  config.substrate.modules.ai.clients.models.agentgateway = {
    tags = [ "profile:ai" ];

    # Provider data lives in lib/agentgateway.nix so the Windows bundle
    # (packages/opencode-windows.nix) generates from the same source.
    homeManager.hdwlinux.ai.clients.models.providers.agentgateway =
      import ../../../../lib/agentgateway.nix;
  };
}
