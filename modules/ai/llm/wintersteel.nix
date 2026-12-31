{
  config.substrate.modules.ai.llm.wintersteel = {
    tags = [
      "host:wintersteel"
      "service:ai:llm"
    ];

    nixos = {
      config.hdwlinux.ai.llm.models = {
        "Qwen4-35B-A3B-NInfer" = {
          # The model ID ninfer-serve presents to API clients.
          name = "qwen4-35b-a3b";
          type = "ninfer";
          backends = [ "ninfer" ];
          categories = [
            "coding"
            "long-context"
            "reasoning"
          ];
          priority = 15;
          settings.ninfer = {
            model = {
              vision = true;
            };
            engine = {
              max_context = 500000;
              max_concurrency = 4;
              kv_dtype = "fp8";
              linear_state_dtype = "fp32";
              ple_placement = "auto";
              context_capacity = "24GiB";
              memory_headroom = "1GiB";
              prefill_chunk = 4096;
              cuda_graph = true;
            };
            speculative = {
              backend = "dflash2";
              draft_tokens = 7;
              proposal_head = "optimized";
            };
            vision = {
              memory_budget = "1GiB";
            };
          };
          files = [
            {
              type = "huggingface";
              repo = "neroued/Qwen4-35B-A3B-NInfer";
              name = "qwen4_35b_a3b.ninfer";
              sha256 = "7bc003cc38e087cd948caba1e297236577c14c076fbd853503aee3589530c072";
            }
          ];
        };

        # Basalt serves Meta's NVFP4 release bit for bit — text weights, vision
        # tower, and the DFlash 2 drafter bundled in one 17.98 GiB pack — with
        # on-demand load/unload and up to 64 concurrent slots under llama-swap.
        # Nothing downloads this pack until the llama-swap service builds.
        "Muse-Glimmer-1.5-30B-NVFP4-Basalt" = {
          # The ID clients address through the gateway; Basalt presents the
          # pack's own name, so llama-swap forwards whatever the client asked.
          name = "muse-glimmer-1.5-30b";
          type = "basalt";
          backends = [ "basalt" ];
          settings.basalt = {
            # int8 KV over nvfp4 to preserve the pack's fidelity (the engine
            # docs' recommendation).
            kv = "int8";
            max-context = 131072;
            # Four concurrent requests (qwen4 runs four as well). Batch windows
            # size for N at start; the KV pool stays elastic (--kv-pool on).
            max-running = 4;
            spec = 16;
            vision = "dynamic";
          };
          files = [
            {
              type = "huggingface";
              repo = "jesdga/Muse-Glimmer-1.5-Basalt";
              name = "Muse-Glimmer-1.5-30B-NVFP4.basalt";
              # Git LFS object hash of the pack content, as served by the
              # resolve URL.
              sha256 = "81e22de281e86879333edc91f5a0b1c9e0bbd98c58f9a6da013921260cab385e";
            }
          ];
        };

        "Qwen3-Embedding-8B-Q8_0" = {
          type = "gguf";
          categories = [ "embedding" ];
          settings.llama-cpp = {
            batch-size = 8192;
            embedding = true;
            fit = "off";
            flash-attn = "on";
            kv-unified-per-slot = 8192;
            load-mode = "none";
            n-gpu-layers = "all";
            parallel = 2;
            pooling = "last";
            ubatch-size = 8192;
          };
          files = [
            {
              type = "huggingface";
              repo = "Qwen/Qwen3-Embedding-8B-GGUF";
              name = "Qwen3-Embedding-8B-Q8_0.gguf";
              sha256 = "d20ddc71e8a5c4344f2343481e242233a997dc5eaff442427a945836c97b4deb";
            }
          ];
        };

        # Qwen publishes no reranker GGUF and many community conversions drop
        # cls.output.weight; this conversion is reported to score correctly.
        "Qwen3-Reranker-4B-Q8_0" = {
          type = "gguf";
          categories = [ "reranker" ];
          settings.llama-cpp = {
            batch-size = 8192;
            embedding = true;
            fit = "off";
            flash-attn = "on";
            kv-unified-per-slot = 8192;
            load-mode = "none";
            n-gpu-layers = "all";
            parallel = 2;
            pooling = "rank";
            reranking = true;
            ubatch-size = 8192;
          };
          files = [
            {
              type = "huggingface";
              repo = "Voodisss/Qwen3-Reranker-4B-GGUF-llama_cpp";
              name = "Qwen3-Reranker-4B.Q8_0.gguf";
              sha256 = "102ac400d68f02877c2fdfecf0732872652298448352b6faf28ec7f8dca8c913";
            }
          ];
        };
      };
    };
  };
}
