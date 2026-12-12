{
  config.substrate.modules.users.craig.work.models = {
    tags = [
      "user:craig:work"
      "profile:ai"
    ];

    homeManager =
      { lib, ... }:
      let
        # Work host tiers by decision weight: GPT-6 Astra (Grove/OpenAI,
        # flagship-priced) carries decision-making aliases (orchestration,
        # analysis) where capability pays for itself; Kimi K2.7 Code
        # (Grove misc, Fireworks-hosted, coding-specialized) handles
        # high-volume coding/review cheaply; Fireworks Spot routers (50% off
        # Standard) are failover; Flex (50% off, slower, no 429s) only backs
        # latency-tolerant aliases. GitHub Copilot (cheapest for
        # Claude/OpenAI under MongoDB's contract) is the last resort.
        # No deepseek: it is being retired for us.
        mk = provider: model: { inherit provider model; };
        router = model: mk "fireworks-ai" "accounts/fireworks/routers/${model}";
      in
      {
        hdwlinux.ai.clients.models = {
          aliases = lib.mkDefault {
            analysis = {
              models = [
                (mk "ai-gateway-openai" "gpt-6-astra")
                (router "kimi-k3p1-pro-spot")
                (router "glm-5p3-spot")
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
                (mk "ai-gateway-misc" "kimi-k2.7-code")
                (router "glm-5p3-spot")
                (mk "github-copilot" "mai-code-2")
              ];
            };
            coding = {
              models = [
                (mk "ai-gateway-misc" "kimi-k2.7-code")
                (router "kimi-k3p1-pro-spot")
                (mk "ai-gateway-openai" "gpt-6-astra")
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
                (mk "ai-gateway-openai" "gpt-6-astra")
                (router "qwen4-max-spot")
                (router "glm-5p3-spot")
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
