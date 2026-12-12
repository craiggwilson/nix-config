{
  config.substrate.modules.ai.clients.models.agentgateway = {
    tags = [ "profile:ai" ];

    homeManager.hdwlinux.ai.clients.models.providers.agentgateway = {
      baseURL = "https://agents.wilsonfamilyhq.com/v1";
      displayName = "AgentGateway";
      # The gateway translates every client format to whatever each upstream speaks.
      formats = [
        "anthropic"
        "completions"
        "gemini"
        "responses"
      ];

      # OpenCode binds a provider to one SDK package, so models that should use
      # different API formats need separate providers. The discovery plugin
      # builds these groups from the gateway's single model listing.
      groups = [
        {
          format = "responses";
          id = "agentgateway-copilot";
          modelIdPrefix = "copilot/";
          name = "AgentGateway - Copilot";
          ownedBy = "copilot";
        }
        {
          format = "completions";
          id = "agentgateway-opencode-go";
          modelIdPrefix = "opencode-go/openai/";
          name = "AgentGateway - OpenCode Go (Completions)";
          ownedBy = "opencode-go/openai";
        }
        {
          format = "responses";
          id = "agentgateway-opencode-go-responses";
          modelIdPrefix = "opencode-go/openai-responses/";
          name = "AgentGateway - OpenCode Go (Responses)";
          ownedBy = "opencode-go/openai-responses";
        }
        {
          format = "anthropic";
          id = "agentgateway-opencode-go-anthropic";
          modelIdPrefix = "opencode-go/anthropic/";
          name = "AgentGateway - OpenCode Go (Anthropic)";
          ownedBy = "opencode-go/anthropic";
        }
        {
          format = "gemini";
          id = "agentgateway-opencode-go-google";
          modelIdPrefix = "opencode-go/google/";
          name = "AgentGateway - OpenCode Go (Google)";
          ownedBy = "opencode-go/google";
        }
        {
          format = "completions";
          id = "agentgateway-wintersteel";
          # Bare host prefix: the gateway's owned_by values nest
          # (wintersteel/llama-cpp/openai, …) and would otherwise spawn
          # unconfigured dynamic groups the grove allowlist can't name.
          modelIdPrefix = "wintersteel/";
          name = "AgentGateway - Wintersteel (OpenAI)";
        }
        # Virtual models (tiers) have bare ids, so this group is the fallback.
        {
          format = "completions";
          id = "agentgateway-virtual";
          name = "AgentGateway - Tiers";
          ownedBy = "virtual";
        }
      ];
    };
  };
}
