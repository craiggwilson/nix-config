{
  config.substrate.modules.ai.clients.models = {
    tags = [ "profile:ai" ];

    homeManager =
      { config, lib, ... }:
      let
        aliasNames = [
          "analysis"
          "balanced"
          "code-review"
          "coding"
          "fast"
          "orchestration"
          "research"
          "writing"
        ];

        # A group registers one provider binding per API format for clients
        # that cannot multiplex formats under a single provider.
        groupType = lib.types.submodule (
          { ... }:
          {
            options = {
              format = lib.mkOption {
                description = "API format this group's provider binding speaks.";
                type = lib.types.enum [
                  "anthropic"
                  "completions"
                  "gemini"
                  "responses"
                ];
              };

              id = lib.mkOption {
                description = "Provider id this group registers under.";
                type = lib.types.str;
              };

              modelIdPrefix = lib.mkOption {
                description = "Prefix of provider-discovered model ids claimed by this group.";
                type = lib.types.nullOr lib.types.str;
                default = null;
              };

              name = lib.mkOption {
                description = "Human-readable group name.";
                type = lib.types.str;
              };

              ownedBy = lib.mkOption {
                description = "Model owner whose discovered models route to this group; checked before modelIdPrefix.";
                type = lib.types.nullOr lib.types.str;
                default = null;
              };
            };
          }
        );

        providerType = lib.types.submodule (
          { name, ... }:
          {
            options = {
              auth = lib.mkOption {
                description = "Static credential sent as a request header. Null when the client authenticates some other way (OAuth, built-in key handling).";
                type = lib.types.nullOr (
                  lib.types.submodule {
                    options = {
                      header = lib.mkOption {
                        description = "Header that carries the credential.";
                        type = lib.types.str;
                        default = "Authorization";
                      };

                      prefix = lib.mkOption {
                        description = "Text placed before the secret in the header value.";
                        type = lib.types.str;
                        default = "Bearer ";
                      };

                      secret = lib.mkOption {
                        description = "Name of the environment variable holding the credential.";
                        type = lib.types.str;
                      };
                    };
                  }
                );
                default = null;
              };

              baseURL = lib.mkOption {
                description = "API base URL. Null for providers that clients already ship.";
                type = lib.types.nullOr lib.types.str;
                default = null;
              };

              builtin = lib.mkOption {
                description = "Clients already ship their own definition of this provider, so only its id matters.";
                type = lib.types.bool;
                default = false;
              };

              displayName = lib.mkOption {
                description = "Human-readable provider name for UI display.";
                type = lib.types.str;
                default = name;
              };

              formats = lib.mkOption {
                description = "API formats the endpoint accepts. Clients choose which one to speak.";
                type = lib.types.listOf (
                  lib.types.enum [
                    "anthropic"
                    "completions"
                    "gemini"
                    "responses"
                  ]
                );
                default = [ "completions" ];
              };

              groups = lib.mkOption {
                description = ''
                  Model groups for providers whose models span multiple API
                  formats. Clients that bind one format per provider (e.g.
                  OpenCode) address each group's models through its own
                  provider registration; alias resolution qualifies model ids
                  with the claiming group's id. Empty when the provider needs
                  no format splitting.
                '';
                type = lib.types.listOf groupType;
                default = [ ];
              };

              settings = lib.mkOption {
                description = "Client-specific overrides, keyed by client (e.g. opencode).";
                type = lib.types.attrsOf lib.types.anything;
                default = { };
              };
            };
          }
        );

        aliasType = lib.types.submodule {
          options = {
            models = lib.mkOption {
              description = "Ordered list of provider/model entries. First is the primary model; the rest form the fallback chain.";
              type = lib.types.listOf (
                lib.types.submodule {
                  options = {
                    provider = lib.mkOption {
                      description = "Provider id, a key of `providers`.";
                      type = lib.types.str;
                    };

                    model = lib.mkOption {
                      description = "Model id as discovered from the provider.";
                      type = lib.types.str;
                    };
                  };
                }
              );
            };
          };
        };

        cfg = config.hdwlinux.ai.clients.models;
        configuredAliases = builtins.attrNames cfg.aliases;
        invalidAliases = lib.filter (key: !(builtins.elem key aliasNames)) configuredAliases;
        referencedProviders = lib.concatMap (alias: map (entry: entry.provider) alias.models) (
          lib.attrValues cfg.aliases
        );
        missingProviders = lib.unique (lib.filter (id: !(cfg.providers ? ${id})) referencedProviders);

        # Resolve one alias entry to the model string clients address it by:
        # providers that split their models into format groups qualify the
        # model with the claiming group's id; everything else passes through.
        resolveEntry =
          entry:
          let
            provider = cfg.providers.${entry.provider} or null;
            groups = if provider == null then [ ] else provider.groups;
          in
          if groups == [ ] then
            "${entry.provider}/${entry.model}"
          else
            let
              prefixed = lib.findFirst (
                g: g.modelIdPrefix != null && lib.hasPrefix g.modelIdPrefix entry.model
              ) null groups;
              group =
                if prefixed != null then prefixed else lib.findFirst (g: g.modelIdPrefix == null) null groups;
            in
            "${group.id}/${
              if prefixed != null then lib.removePrefix group.modelIdPrefix entry.model else entry.model
            }";
      in
      {
        options.hdwlinux.ai.clients.models = {
          aliasNames = lib.mkOption {
            description = "Valid alias names for model aliases.";
            type = lib.types.listOf lib.types.str;
            readOnly = true;
            default = aliasNames;
          };

          aliases = lib.mkOption {
            description = "Model aliases that map to a specific provider and model.";
            type = lib.types.attrsOf aliasType;
            default = { };
          };

          providers = lib.mkOption {
            description = "Connection details of AI model providers. Models are discovered, never listed here.";
            type = lib.types.attrsOf providerType;
            default = { };
          };

          resolvedAliases = lib.mkOption {
            description = ''
              Each alias resolved to its ordered list of client-addressable
              model strings. First is the primary model; the rest form the
              fallback chain.
            '';
            type = lib.types.attrsOf (lib.types.listOf lib.types.str);
            readOnly = true;
            default = lib.mapAttrs (_: alias: map resolveEntry alias.models) cfg.aliases;
          };
        };

        config.assertions = [
          {
            assertion = invalidAliases == [ ];
            message = "Invalid alias names: ${builtins.concatStringsSep ", " invalidAliases}. Valid names are: ${builtins.concatStringsSep ", " aliasNames}";
          }
          {
            assertion = lib.all (alias: alias.models != [ ]) (lib.attrValues cfg.aliases);
            message = "Every model alias must define at least one entry in `models`.";
          }
          {
            assertion = missingProviders == [ ];
            message = "Aliases refer to unknown providers: ${builtins.concatStringsSep ", " missingProviders}.";
          }
        ];
      };
  };

}
