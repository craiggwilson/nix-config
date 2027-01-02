{
  config.substrate.modules.programs.opencode = {
    tags = [
      "profile:ai"
    ];

    homeManager =
      {
        config,
        lib,
        pkgs,
        wrap,
        ...
      }:
      let
        # Aliases resolve through the models registry to client-addressable
        # model strings; first entry is the primary model.
        resolveAliases = aliasName: config.hdwlinux.ai.clients.models.resolvedAliases.${aliasName};

        # Primary model for single-model consumers (agent definitions, title)
        resolveAlias = aliasName: lib.head (resolveAliases aliasName);

        # Transform agent-level tool permissions into OpenCode v2 permissions.
        transformTools =
          tools:
          lib.mapAttrsToList (name: effect: {
            action = renameAction name;
            resource = "*";
            inherit effect;
          }) tools;

        # v2 renames: bash -> shell, task -> subagent; write merges into edit.
        renameAction =
          name:
          {
            bash = "shell";
            task = "subagent";
            write = "edit";
          }
          .${name} or name;

        # Convert the v1-style grouped permission map (tool -> "allow"/"ask"/"deny"
        # or pattern -> permission) into opencode v2's ordered permissions array of
        # { action, resource, effect }. Wildcards come first because OpenCode uses
        # the last matching rule.
        permissionArray =
          tools:
          let
            entries = lib.flatten (
              lib.mapAttrsToList (
                action: value:
                let
                  action' = renameAction action;
                in
                if builtins.isString value then
                  [
                    {
                      action = action';
                      resource = "*";
                      effect = value;
                    }
                  ]
                else
                  lib.mapAttrsToList (resource: effect: {
                    action = action';
                    inherit resource effect;
                  }) value
              ) tools
            );
            split = lib.partition (e: e.resource == "*") entries;
          in
          lib.unique (split.right ++ split.wrong);

        # The orchestrator is registered by oh-my-opencode-slim (from our prompt
        # and the same model alias), so it is left out here to avoid a second
        # definition competing with the plugin's.
        agentConfig = lib.mapAttrs (
          name: agent:
          {
            inherit (agent) color description mode;
            model = resolveAlias agent.model;
            system = "{file:${config.home.homeDirectory}/.config/opencode/prompts/agents/${name}.md}";
            request.body.temperature = agent.temperature;
          }
          // lib.optionalAttrs (agent.tools != { }) { permissions = transformTools agent.tools; }
        ) (lib.removeAttrs config.hdwlinux.ai.clients.agents [ "orchestrator" ]);

        commandConfig = lib.mapAttrs (name: command: {
          inherit (command) description;
          template = "{file:${config.home.homeDirectory}/.config/opencode/prompts/commands/${name}.md}";
        }) config.hdwlinux.ai.clients.commands;

        modelProviders = config.hdwlinux.ai.clients.models.providers;

        # OpenCode's spelling of each API format; a provider can pin its own package.
        formatPackages = {
          anthropic = "@opencode/ai/providers/anthropic-compatible";
          completions = "@opencode/ai/providers/openai-compatible";
          gemini = "@opencode/ai/providers/google";
          responses = "@opencode/ai/providers/openai-compatible/responses";
        };

        # The discovery plugin derives agentgateway's groups from this provider;
        # clients already ship the built-in ones.
        providers = lib.mapAttrs (
          _: provider:
          {
            name = provider.displayName;
            package =
              provider.settings.opencode.package or formatPackages.${
                if lib.elem "completions" provider.formats then "completions" else lib.head provider.formats
              };
            settings.baseURL = provider.baseURL;
          }
          // lib.optionalAttrs ((provider.settings.opencode or {}) ? models) {
            # Providers without runtime discovery (e.g. a local fermion server)
            # enumerate their models here instead.
            models = provider.settings.opencode.models;
          }
          // lib.optionalAttrs (provider.auth != null) {
            env = [ provider.auth.secret ];
            headers.${provider.auth.header} = "${provider.auth.prefix}{env:${provider.auth.secret}}";
          }
        ) (lib.filterAttrs (_: p: p.baseURL != null && !p.builtin) modelProviders);
        ruleInstructions = lib.mapAttrsToList (
          name: _rule: "${config.home.homeDirectory}/.config/opencode/prompts/rules/${name}.md"
        ) config.hdwlinux.ai.clients.rules;

        # Opencode theme derived from the active hdwlinux theme colors
        opencodeTheme = import ./_theme.nix config.hdwlinux.theme.colors;

        # OpenCode reads {env:NAME} from its own environment, so a secret header
        # is spelled that way here and the launcher below supplies the value.
        # The registry records only that a secret is needed; this is where that
        # becomes OpenCode's syntax.
        mcpHeaders =
          headers:
          lib.mapAttrs (
            _: value: if builtins.isString value then value else "${value.prefix}{env:${value.secret}}"
          ) headers;

        mcpOauth =
          oauth:
          let
            client = oauth.clients.opencode or { };
          in
          {
            client_id = client.clientId;
            callback_port = client.callbackPort;
            redirect_uri = client.redirectUri;
          }
          // lib.optionalAttrs (oauth.discoveryUrl != null) {
            auth_server_metadata_url = oauth.discoveryUrl;
          }
          // lib.optionalAttrs (oauth.scopes != [ ]) {
            scope = lib.concatStringsSep " " oauth.scopes;
          };

        # Secrets the launcher loads from their materialized files: MCP header
        # secrets, plus any contributed by plugin submodules.
        mcpSecretLoads = lib.concatMapStringsSep "\n" (
          name:
          let
            secretFile = config.secretspec.entries.${name}.file.path;
          in
          ''
            secretName=${lib.escapeShellArg name}
            secretFile=${lib.escapeShellArg secretFile}
            if [[ ! -s "$secretFile" ]]; then
              printf '%s\n' "opencode: secret file for $secretName is missing or empty; restart secretspec-materialize.service" >&2
              exit 1
            fi
            printf -v "$secretName" '%s' "$(<"$secretFile")"
            export "$secretName"
          ''
        ) mcpSecretNames;

        mcpServers =
          lib.mapAttrs
            (
              _: server:
              if server ? stdio then
                {
                  type = "local";
                  command = [ server.stdio.command ] ++ server.stdio.args;
                }
              else
                lib.filterAttrs (_: value: value != { }) {
                  type = "remote";
                  url = server.http.url;
                  headers = mcpHeaders server.http.headers;
                  oauth =
                    if server.http.oauth == null then
                      { }
                    else if builtins.isBool server.http.oauth then
                      server.http.oauth
                    else
                      mcpOauth server.http.oauth;
                }
            )
            # OpenCode uses the shared remote Context7 server; other MCP clients
            # retain the local stdio server.
            (lib.removeAttrs config.hdwlinux.ai.clients.mcpServers [ "context7-mcp" ]);
        mcpSecretNames = lib.unique (
          config.hdwlinux.ai.clients.mcpServersSecretNames ++ config.hdwlinux.opencode.secretNames
        );
        opencodePackage =
          if mcpSecretNames == [ ] then
            pkgs.opencode
          else
            (wrap.package {
              package = pkgs.opencode;
              name = "opencode";
              # Load materialized secrets from disk so OpenCode does not
              # resolve 1Password-backed values on every launch.
              preHook = mcpSecretLoads;
            }).overrideAttrs
              (_: {
                # Home Manager uses these to recognize OpenCode 2 for cli.json.
                inherit (pkgs.opencode) pname version;
              });

      in
      {
        options.hdwlinux.opencode.secretNames = lib.mkOption {
          description = ''
            secretspec entries the OpenCode launcher loads into its environment
            from their materialized files. Plugin submodules contribute the
            secrets they need here instead of the launcher naming them.
          '';
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };

        # MCP header secrets are materialized once per login and loaded by the
        # OpenCode launcher, rather than resolved by secretspec at each launch.
        config.secretspec.entries = lib.genAttrs mcpSecretNames (_: {
          file = { };
        });
        # Keep terminal-only preferences in OpenCode's separate CLI config.
        # Herdr's module adds CLI plugins through the same option, so keep one
        # Home Manager owner for cli.json instead of defining it via xdg.configFile.
        config.programs.opencode.cli = {
          animations = true;
          diffs.wrap = "word";
          session = {
            sidebar = "auto";
            scrollbar = false;
            thinking = "hide";
          };
          # No session tabs: herdr's multiplexer owns the panes.
          tabs.mode = "off";
          terminal.copy = "manual";
          theme.name = "opencode";
        };

        config.xdg.configFile = lib.mkMerge [
          (lib.mapAttrs' (
            name: command: lib.nameValuePair "opencode/prompts/commands/${name}.md" { source = command.prompt; }
          ) config.hdwlinux.ai.clients.commands)
          (lib.mapAttrs' (
            name: rule: lib.nameValuePair "opencode/prompts/rules/${name}.md" { source = rule.prompt; }
          ) config.hdwlinux.ai.clients.rules)
          (lib.mapAttrs' (
            name: agent: lib.nameValuePair "opencode/prompts/agents/${name}.md" { source = agent.prompt; }
          ) config.hdwlinux.ai.clients.agents)
        ];

        config.programs.opencode = {
          enable = true;

          package = opencodePackage;

          # The MCP servers are rendered below rather than taken from
          # programs.mcp.servers, which cannot carry a secret header.
          enableMcpIntegration = false;

          themes.hdwlinux = opencodeTheme;

          settings = {
            inherit providers;
            # v2 dropped small_model; the built-in title agent carries the fast model now.
            agents = agentConfig // {
              title.model = resolveAlias "fast";
            };
            commands = commandConfig;
            instructions = ruleInstructions;
            permissions = permissionArray config.hdwlinux.ai.clients.tools;
          }
          // lib.optionalAttrs (mcpServers != { }) {
            mcp.servers = mcpServers;
          };
        };
      };
  };

  # Register Keycloak as a reusable OAuth integration for OpenCode providers.
  config.substrate.modules.programs.opencode.keycloak-auth = {
    tags = [
      "profile:ai"
    ];

    homeManager =
      { pkgs, ... }:
      {
        programs.opencode.settings.plugins = [
          {
            package = "${pkgs.hdwlinux.opencode-keycloak-auth}/lib/node_modules/opencode-keycloak-auth";
            # Options live in lib/opencode-keycloak.nix so the Windows
            # bundle (packages/opencode-windows.nix) uses the same ones.
            options = import ../../../lib/opencode-keycloak.nix;
          }
        ];
      };
  };

  config.substrate.modules.programs.opencode.hindsight = {
    tags = [ "profile:ai" ];

    homeManager =
      { config, lib, pkgs, ... }:
      let
        home = config.home.homeDirectory;
        kb = "${home}/Projects/github.com/craiggwilson/kb";

        # Paths assigned to each named bank. mapPathToBank is generated from
        # this so the configuration reads as bank -> paths.
        bankPaths = {
          wilsonfamilyhq = [
            "${home}/Projects/github.com/craiggwilson/nix-config"
            "${home}/Projects/github.com/craiggwilson/nix-private"
            "${home}/Projects/github.com/craiggwilson/substrate"
            "${home}/Projects/github.com/craiggwilson/homelab"
          ];
          craig = [ kb ];
          # Org roots, not individual repos: mapPathToBank matches on longest
          # path prefix, so every repo beneath these orgs — including future
          # clones — routes to the work bank.
          mongodb = [
            "${home}/Projects/github.com/10gen"
            "${home}/Projects/github.com/mongodb"
            "${home}/Projects/github.com/xgen-cloud"
            # The work vault: interactive sessions here are MongoDB work too
            # (the unattended tasks already force mongodb via HINDSIGHT_BANK_ID).
            "${home}/Projects/github.com/craiggwilson/kb-work"
          ];
        };

        mapPathToBank = lib.listToAttrs (
          lib.concatLists (
            lib.mapAttrsToList (
              bank: paths:
              map (path: {
                name = path;
                value = bank;
              }) paths
            ) bankPaths
          )
        );
      in
      {
        # The plugin reads HINDSIGHT_API_TOKEN from its environment; the
        # launcher loads it from the materialized file. The ref lives here
        # with the plugin; the opencode module adds file = { } centrally.
        hdwlinux.opencode.secretNames = [ "HINDSIGHT_API_TOKEN" ];

        secretspec.entries.HINDSIGHT_API_TOKEN = {
          description = "API token for the self-hosted Hindsight memory service.";
          ref = {
            vault = "Craig";
            item = "Hindsight";
            field = "api_key";
          };
        };

        programs.opencode.settings.plugins = [
          "${pkgs.hdwlinux.hindsight-coding-agents}/lib/node_modules/@vectorize-io/hindsight-coding-agents"
        ];

        home.file.".hindsight/coding-agent.json".text = builtins.toJSON {
          apiUrl = "https://hindsight.wilsonfamilyhq.com:8443";
          apiTokenEnv = "HINDSIGHT_API_TOKEN";
          autoInject = "recall";
          # No static bankId: mapPathToBank routes the three named banks, and
          # everything else gets a per-repo dynamic bank. A static bankId
          # swallowed all of this into one bank (craig-interactive).
          dynamicBankId = true;
          bankIdTemplate = "coding-agent::{gitProject}";
          inherit mapPathToBank;
          defaultBankConfig = {
            enable_auto_consolidation = false;
            enable_observations = false;
          };
          manageBankConfig = true;
          autoUpdate = false;
          pageTriggerType = "manual";
          recallOptions = {
            budget = "low";
            max_tokens = 2000;
            types = null;
          };
          retainMetadata = {
            repo = "{gitProject}";
            workspace = "{project}";
          };
          retainExtractionMode = "chunks";
          retainTags = [
            "project:{gitProject}"
            "workspace:{project}"
          ];
          banks = {
            # Non-repo paths fall back to the directory basename, so a
            # session started in ~ resolves to "coding-agent::craig";
            # converge that onto the personal bank.
            "coding-agent::craig" = {
              bank = "craig";
            };
            craig = {
              retainExtractionMode = "verbose";
              pages = {
                "Component map" = false;
                "Conventions and patterns" = false;
              };
              customPages = {
                "Life dashboard" = {
                  source_query = "What are Craig's current active projects, recurring commitments, upcoming deadlines, and recent decisions across personal and work life?";
                };
              };
            };
          };
          toolGuideExtra = "Banks are routed by working directory: MongoDB org repos and kb-work -> mongodb, kb and ~ -> craig, the homelab repos -> wilsonfamilyhq, everything else -> a per-repo coding-agent::{gitProject} bank. Use project/workspace tags to distinguish repositories, and prefer matching project context for code-specific decisions. User preferences are shared across projects; verify implementation details against the current repository.";
        };
      };
  };

  config.substrate.modules.programs.opencode.ponytail = {
    tags = [
      "profile:ai"
    ];

    homeManager = {
      programs.opencode.settings.plugins = [
        # Pinned to an exact version: OpenCode leaves a bare plugin name on the
        # version it first installed, so it never picks up new releases on its own.
        "@dietrichgebert/ponytail@5.3.3"
      ];
    };
  };

  config.substrate.modules.programs.opencode.oh-my-opencode-slim = {
    tags = [
      "profile:ai"
    ];

    homeManager =
      {
        config,
        pkgs,
        ...
      }:
      let
        # Ordered fallback chain consumed by oh-my-opencode-slim, resolved
        # through the models registry. First entry is the primary model.
        resolveAliases = aliasName: config.hdwlinux.ai.clients.models.resolvedAliases.${aliasName};

        # A single host-aware preset: aliases resolve to opencode-go models on personal
        # hosts and AI Gateway models on the work host, so no per-host preset switching is needed
        hdwlinux = {
          orchestrator = {
            model = resolveAliases config.hdwlinux.ai.clients.agents.orchestrator.model;
          };
        };
      in
      {
        programs.opencode.settings.plugins = [
          # Pinned to master for the Herdr Desktop adapter (HC_TERMINAL_ID), which
          # is not in 3.0.7. Bump rev and the source/deps hashes in the package.
          {
            package = "${pkgs.hdwlinux.oh-my-opencode-slim}/lib/node_modules/oh-my-opencode-slim";
          }
        ];

        xdg.configFile."opencode/oh-my-opencode-slim.json" = {
          text = builtins.toJSON {
            multiplexer = {
              type = "auto";
              layout = "main-vertical";
              main_pane_size = 60;
            };
            preset = "hdwlinux";
            # The orchestrator routes to our own agents
            # (hdwlinux.ai.clients.agents) instead of these built-ins; its
            # prompt is ours too (agents/prompts/orchestrator.md, below).
            disabled_agents = [
              "council"
              "designer"
              "explorer"
              "fixer"
              "librarian"
              "observer"
              "oracle"
            ];
            presets = {
              inherit hdwlinux;
            };
          };
        };

        # Replaces oh-my-opencode-slim's built-in orchestrator prompt whole with
        # our orchestrator agent's (hdwlinux.ai.clients.agents.orchestrator).
        xdg.configFile."opencode/oh-my-opencode-slim/orchestrator.md".source =
          config.hdwlinux.ai.clients.agents.orchestrator.prompt;
      };
  };
}
