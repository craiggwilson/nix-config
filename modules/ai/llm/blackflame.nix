{
  config.substrate.modules.ai.llm.blackflame = {
    tags = [
      "host:blackflame"
      "service:ai:fermion"
    ];

    nixos = {
      config.hdwlinux.ai.llm.models = {
        "Neutrino-2" = {
          # The model ID `fermion serve` resolves the staged weights by, and the
          # ID the OpenAI-compatible API presents to clients.
          name = "neutrino-2";
          type = "fermion";
          backends = [ "fermion" ];
          categories = [
            "coding"
            "reasoning"
          ];
          settings.fermion = {
            # 65K verified empirically on this 8 GB card (2026-12-28): a 60K-token
            # prompt peaks at 7.26/8.19 GiB with the 4-bit Fermion-KV cache ("auto"
            # picks it here). Above 32K tokens of live context the draft head steps
            # aside and decode falls from ~113 to ~75 tok/s.
            ctx = "65k";
            kv = "auto";
            # fermion's default 4096 ceiling silently clamps client max_tokens;
            # OpenCode sends the model's output limit per step, and reasoning
            # tokens count toward the cap, so deep thinking would starve the
            # answer. 16384 matches the model's designed reply budget.
            "max-new-ceiling" = 16384;
          };
          # sha256s are the ones fermion's own runtime pins in profiles.py and
          # the model card publishes. The draft head is the 131 MB speculative
          # decoding helper — output-identical speedup. Weights are staged
          # read-only in the store; the service runs with HF_HUB_OFFLINE=1.
          # Fermion Community License 1.1: free for personal/research use.
          files = [
            {
              name = "neutrino-2-server.weights";
              repo = "FermionResearch/Neutrino-2";
              sha256 = "6829da9862772172c0b299a882e1529d4fbdf615f32700a428912c63bdeac7be";
            }
            {
              name = "neutrino-2-draft-server.weights";
              repo = "FermionResearch/Neutrino-2-Draft";
              role = "draft";
              sha256 = "944a3108b1f71405c511f8b38433926332d243b5d76780ad9b2b55e0db810718";
            }
          ];
        };
      };
    };
  };
}
