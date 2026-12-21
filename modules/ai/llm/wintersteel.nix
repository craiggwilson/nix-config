let
  qwen4Files = [
    {
      type = "huggingface";
      role = "model";
      repo = "ggml-org/Qwen4-35B-A3B-GGUF";
      name = "Qwen4-35B-A3B-Q4_K_M-00001-of-00003.gguf";
      sha256 = "3541f3a49fa532033534566924d059f408365636fb0bb7e43743e3a1868e972c";
    }
    {
      type = "huggingface";
      role = "model";
      repo = "ggml-org/Qwen4-35B-A3B-GGUF";
      name = "Qwen4-35B-A3B-Q4_K_M-00002-of-00003.gguf";
      sha256 = "5adee87dac6970b651dae0221d822f8ffbe99f3dbd49b9f654c750ae091a0634";
    }
    {
      type = "huggingface";
      role = "model";
      repo = "ggml-org/Qwen4-35B-A3B-GGUF";
      name = "Qwen4-35B-A3B-Q4_K_M-00003-of-00003.gguf";
      sha256 = "70d8ede707bb6c36bdd91c3d728b76378e61a991177cdcc7b65bee70dde5f5e7";
    }
    {
      type = "huggingface";
      role = "mmproj";
      repo = "ggml-org/Qwen4-35B-A3B-GGUF";
      name = "mmproj-Qwen4-35B-A3B-Q8_0.gguf";
      sha256 = "a9a7a9f782a7865bf7df063814d0c7914d4c726979c397f9bcad7bd8a79cc491";
    }
  ];
  qwen4MtpFile = {
    type = "huggingface";
    role = "draft";
    repo = "ggml-org/Qwen4-35B-A3B-GGUF";
    name = "mtp-Qwen4-35B-A3B-Q4_0.gguf";
    sha256 = "65db70f620a446b38b027c5e74ae6414b4a082b0fb357fc2d92cdd245f1256e5";
  };
in
{
  config.substrate.modules.ai.llm.wintersteel = {
    tags = [
      "host:wintersteel"
      "service:ai:llm:models"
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
              max_concurrency = 3;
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

        # Listed for reference only; no backend references it, so it is not downloaded.
        "Qwen4-35B-A3B-Q4_K_M-MTP" = {
          type = "gguf";
          backends = [ ];
          files = qwen4Files ++ [ qwen4MtpFile ];
        };

        # Vision/video: the mmproj carries clip.vision.projector_type =
        # muse-glimmer-1.5, handled by upstream mtmd (llama.cpp PR #35153,
        # carried by the pinned b13559 tag). The INT4 Q4_K_M projector is the
        # exact conversion of Meta's INT4 vision weights, pairing with the
        # INT4-QAT-derived text model; switch to the BF16 mmproj only if
        # vision quality disappoints.
        # No categories or priority yet, so alias routing keeps preferring
        # qwen4-35B-A3B; call Glimmer by its model id until we decide its role.
        "Muse-Glimmer-1.5-30B-UD-Q4_K_XL" = {
          type = "gguf";
          backends = [ "llama-cpp" ];
          settings.llama-cpp = {
            ctx-size = 131072;
            flash-attn = true;
            fit = "off";
            jinja = true;
            load-mode = "none";
            mmproj-offload = true;
            n-gpu-layers = "all";
            parallel = 1;
            # Meta's recommended sampling; the server defaults are temp 0.80, top-k 40.
            temp = 1.0;
            top-k = 64;
            # DFlash-2 block-diffusion drafter: Meta measured shorter drafts as
            # slower than the 16-token block, so keep n-max at 15.
            spec-type = "draft-dflash2";
            spec-draft-n-max = 15;
          };
          files = [
            {
              type = "huggingface";
              role = "model";
              repo = "unsloth/Muse-Glimmer-1.5-30B-GGUF";
              name = "Muse-Glimmer-1.5-30B-UD-Q4_K_XL.gguf";
              sha256 = "638bff03d01a73b9a6efb869f8044e629f42664e947d1fc41956cdc192d584fa";
            }
            {
              type = "huggingface";
              role = "mmproj";
              repo = "unsloth/Muse-Glimmer-1.5-30B-GGUF";
              name = "mmproj-Muse-Glimmer-1.5-30B-Q4_K_M.gguf";
              sha256 = "117d56155de6e58119cc05d29ec1a7a9870c27430ec519648c3323bd3179a629";
            }
            {
              type = "huggingface";
              role = "draft";
              repo = "unsloth/Muse-Glimmer-1.5-30B-GGUF";
              name = "dflash-Muse-Glimmer-1.5-30B-Q4_K_M.gguf";
              sha256 = "06617fd223cfaaa9ced6eb06d926a63e28b91f3ddfe9601de39933203f0e4be9";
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
            flash-attn = true;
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
            flash-attn = true;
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
