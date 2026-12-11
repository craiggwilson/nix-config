{
  config.substrate.modules.users.craig.work.models = {
    tags = [
      "user:craig:work"
      "profile:ai"
    ];

    homeManager =
      { lib, ... }:
      let
        # Work host biases toward open-weight models on Fireworks Spot routers
        # (50% off Standard), falling through other Spot routers, then Flex
        # (50% off, slower, no 429s), then full-rate models (Grove for GLM,
        # Fireworks Standard for Qwen4 Max), and finally GitHub Copilot
        # (cheapest for Claude/OpenAI under MongoDB's contract).
        # No deepseek: it is being retired for us.
        mk = provider: model: { inherit provider model; };
        fw = model: mk "fireworks-ai" "accounts/fireworks/models/${model}";
        router = model: mk "fireworks-ai" "accounts/fireworks/routers/${model}";
      in
      {
        hdwlinux.ai.clients.models = {
          aliases = lib.mkDefault {
            analysis = {
              models = [
                (router "qwen4-max-spot")
                (router "glm-5p3-spot")
                (router "glm-5p3-flex")
                (fw "qwen4-max")
                (router "kimi-k3p1-pro-spot")
                (mk "github-copilot" "gemini-4-neon")
              ];
            };
            balanced = {
              models = [
                (router "glm-5p3-spot")
                (router "glm-5p3-flex")
                (mk "ai-gateway-misc" "fw-glm-5.3")
                (mk "github-copilot" "gpt-6.1-terra")
              ];
            };
            code-review = {
              models = [
                (router "glm-5p3-spot")
                (router "glm-5p3-flex")
                (mk "ai-gateway-misc" "fw-glm-5.3")
                (router "qwen4-max-spot")
                (mk "github-copilot" "mai-code-2")
              ];
            };
            coding = {
              models = [
                (router "qwen4-max-spot")
                (router "glm-5p3-spot")
                (router "glm-5p3-flex")
                (fw "qwen4-max")
                (mk "github-copilot" "mai-code-2")
              ];
            };
            fast = {
              models = [
                (router "glm-5p3-flash-spot")
                (router "glm-5p3-flash-flex")
                (mk "ai-gateway-misc" "fw-glm-5.3-flash")
                (mk "ai-gateway-openai" "gpt-6-luna")
                (mk "github-copilot" "claude-haiku-5.5")
              ];
            };
            orchestration = {
              models = [
                (router "qwen4-max-spot")
                (router "glm-5p3-spot")
                (router "glm-5p3-flex")
                (fw "qwen4-max")
                (mk "ai-gateway-misc" "fw-glm-5.3")
                (mk "github-copilot" "claude-sonnet-5.5")
              ];
            };
            research = {
              models = [
                (router "glm-5p3-flash-spot")
                (router "glm-5p3-flash-flex")
                (mk "ai-gateway-misc" "fw-glm-5.3-flash")
                (mk "ai-gateway-openai" "gpt-6-luna")
                (router "glm-5p3-spot")
              ];
            };
            writing = {
              models = [
                (router "glm-5p3-flash-spot")
                (router "glm-5p3-flash-flex")
                (mk "ai-gateway-misc" "fw-glm-5.3-flash")
                (mk "github-copilot" "claude-haiku-5.5")
                (mk "ai-gateway-misc" "fw-glm-5.3")
              ];
            };
          };

          providers = {
            # The grove-gateway OpenCode plugin auto-provisions these providers,
            # their auth, and their model catalog, so the registry only records
            # their ids for alias resolution. The ids are upstream's canonical
            # `ai-gateway-*` names; the plugin rewrites old `grove-*` ids in
            # memory with a warning per reference.
            ai-gateway-anthropic = {
              builtin = true;
              displayName = "Grove Anthropic";
            };
            ai-gateway-misc = {
              builtin = true;
              displayName = "Grove Misc";
            };
            ai-gateway-openai = {
              builtin = true;
              displayName = "Grove OpenAI";
            };
            fireworks-ai = {
              builtin = true;
              displayName = "Fireworks AI";
            };
            github-copilot = {
              builtin = true;
              displayName = "GitHub Copilot";
            };
          };
        };
      };
  };
}
