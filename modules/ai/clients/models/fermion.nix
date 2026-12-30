{
  config.substrate.modules.ai.clients.models.fermion = {
    # The fermion server binds to localhost on the hosts that run it, and the
    # homeManager class cannot read the nixos service options, so the provider
    # is scoped by host tag instead of deriving from the registry.
    tags = [ "host:blackflame" ];

    homeManager.hdwlinux.ai.clients.models.providers.fermion = {
      # Keep in sync with the service side: the port is
      # hdwlinux.services.fermion.port (default 9294) and the context window is
      # the served model's settings.fermion.ctx (see modules/ai/llm/blackflame.nix).
      baseURL = "http://127.0.0.1:9294/v1";
      displayName = "Fermion (local)";
      formats = [ "completions" ];

      # fermion has no runtime model discovery, so OpenCode needs the model
      # enumerated explicitly; its fallback would assume a 200K context window.
      settings.opencode = {
        models = {
          "neutrino-2" = {
            modelID = "neutrino-2";
            name = "Neutrino-2";
            capabilities = {
              tools = true;
              input = [ "text" ];
              output = [ "text" ];
            };
            # fermion speaks max_tokens (not max_completion_tokens) and streams
            # reasoning in reasoning_content; pin both so the openai-compatible
            # package addresses the fields the server actually reads.
            compatibility = {
              maxTokensField = "max_tokens";
              reasoningField = "reasoning_content";
            };
            limit = {
              context = 65536;
              output = 16384;
            };
          };
        };
      };
    };
  };
}
