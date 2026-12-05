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
  qwen4Settings = {
    fit = "off";
    flash-attn = true;
    kv-unified-per-slot = 524288;
    load-mode = "none";
    load-on-startup = false;
    n-gpu-layers = "all";
    parallel = 2;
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
        "Inkling-2-Mini-UD-Q4_K_XL" = {
          type = "gguf";
          categories = [
            "coding"
            "fast"
            "reasoning"
          ];
          priority = 10;
          settings.llama-cpp = {
            # f16 KV benchmarks faster at long contexts; the Spark has room for the larger cache.
            cache-type-k = "f16";
            cache-type-v = "f16";
            fit = "off";
            flash-attn = true;
            kv-unified-per-slot = 262144;
            load-mode = "none";
            mmproj-offload = true;
            n-gpu-layers = "all";
            # The DSpark drafter (third file) is small; keep it fully on the GPU.
            n-gpu-layers-draft = 99;
            parallel = 3;
            # Depth 2 is the fastest for this model; the third draft token is rarely accepted.
            spec-draft-n-max = 2;
            spec-type = "draft-dspark";
            # TML's recommended sampling; greedy underuses the DSpark drafter.
            min-p = 0.0;
            temp = 1.0;
            top-k = 0;
            top-p = 1.0;
          };
          files = [
            {
              type = "huggingface";
              role = "model";
              repo = "unsloth/Inkling-2-Mini-GGUF";
              name = "Inkling-2-Mini-UD-Q4_K_XL.gguf";
              sha256 = "e64276656f072e9b2197a61723667cbdb71da66a716ffd966e572c21088f3cd3";
            }
            {
              type = "huggingface";
              role = "mmproj";
              repo = "unsloth/Inkling-2-Mini-GGUF";
              name = "mmproj-F16.gguf";
              sha256 = "3bff75ffeb2d6e0371ba7bd42e30d26a7d98aea681fa44b03b5a20891cfa2c5f";
            }
            {
              type = "huggingface";
              role = "draft";
              repo = "unsloth/Inkling-2-Mini-GGUF";
              name = "dspark-Inkling-2-Mini-Q8_0.gguf";
              sha256 = "3da00cf7c31bbe5662b3c0d373ecf782d74d32ef43990acc158ce60c2add72e0";
            }
          ];
        };

        "Qwen3-8B-Q8_0" = {
          type = "gguf";
          categories = [ "fast" ];
          settings.llama-cpp = {
            fit = "off";
            flash-attn = true;
            kv-unified-per-slot = 40960;
            load-mode = "none";
            n-gpu-layers = "all";
            parallel = 2;
          };
          files = [
            {
              type = "huggingface";
              repo = "Qwen/Qwen3-8B-GGUF";
              name = "Qwen3-8B-Q8_0.gguf";
              sha256 = "408b955510e196121c1c375201744783b5c9a43c7956d73fc78df54c66e883d6";
            }
          ];
        };

        "Qwen4-35B-A3B-Q4_K_M-MTP" = {
          type = "gguf";
          categories = [
            "coding"
            "long-context"
            "reasoning"
          ];
          priority = 15;
          settings.llama-cpp = qwen4Settings // {
            spec-draft-n-max = 3;
            spec-type = "draft-mtp";
          };
          files = qwen4Files ++ [ qwen4MtpFile ];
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
