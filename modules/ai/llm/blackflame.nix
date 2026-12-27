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
            # The RTX 4070 Laptop's 8 GB VRAM holds a 32K context with the 4-bit
            # Fermion-KV cache; "auto" picks BF16 or 4-bit by free GPU memory.
            ctx = "32k";
            kv = "auto";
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
