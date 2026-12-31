# A single OpenAI/Anthropic-compatible entry point in front of the inference
# engines on this host: llama-swap starts, health-checks, and stops one engine
# process per model on demand, so the gateway only ever needs one upstream.
#
# Engines map onto models by their ai.llm backend:
#   ninfer    -> ninfer-serve, one rendered TOML per model, port from the CLI
#   llama-cpp -> llama-server per model (the --models-preset router's job,
#                taken over by llama-swap's group router and TTLs)
#   basalt    -> basalt serve, which loads the pack on first request and
#                reports load progress on /health for the proxy to wait on
#
# Dormant unless the host sets hdwlinux.ai.llm.router = "llama-swap"; that
# also switches the standalone ninfer/llama-cpp services off, so the engines
# cannot double-load the GPU.
{
  config.substrate.modules.services.llama-swap = {
    tags = [ "service:ai:llm" ];

    nixos =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        cfg = config.hdwlinux.services.llama-swap;
        toml = import ../../../lib/toml.nix { inherit lib; };
        models = config.hdwlinux.ai.llm.models;

        engines = [
          "basalt"
          "ninfer"
          "llama-cpp"
        ];

        servedModels = lib.filterAttrs (
          _: model: lib.any (engine: lib.elem engine model.backends) engines
        ) models;

        servingBackend = model: lib.findFirst (engine: lib.elem engine model.backends) null engines;

        # File roles map onto engine arguments the way the llama-cpp router
        # preset did: model first, then mmproj, then draft.
        rolePath =
          model: role: (lib.findFirst (file: file.role == role) (lib.head model.paths) model.paths).path;

        roleFlag =
          model: role: flag:
          let
            file = lib.findFirst (f: f.role == role) null model.paths;
          in
          if file == null then "" else "${flag} ${file.path}";

        # settings.<engine> keys are engine option names; they render as
        # --key value, and true as the bare flag (the fermion pattern). Only
        # use booleans for flags that take none: a value-taking flag rendered
        # bare (llama-server's --flash-attn on|off|auto) swallows the next
        # argument and the engine exits before serving.
        renderFlag =
          name: value:
          if builtins.isBool value then
            (if value then "--${name}" else "")
          else
            "--${name} ${toString value}";

        renderFlags =
          settings:
          lib.concatStringsSep " " (lib.filter (flag: flag != "") (lib.mapAttrsToList renderFlag settings));

        # capability hints let llama-swap keep a rerank or embedding job from
        # being swapped out mid-flight.
        capabilityLines =
          model:
          (lib.optional (lib.elem "embedding" model.categories) "embeddings: true")
          ++ (lib.optional (lib.elem "reranker" model.categories) "reranker: true");

        renderModelEntry =
          {
            name,
            cmd,
            ttl ? null,
            capabilities ? [ ],
          }:
          lib.concatStringsSep "\n" (
            [
              "  ${name}:"
              "    cmd: ${cmd}"
              "    checkEndpoint: /health"
            ]
            ++ lib.optional (ttl != null) "    ttl: ${toString ttl}"
            ++ (
              if capabilities == [ ] then
                [ ]
              else
                [ "    capabilities:" ] ++ map (line: "      ${line}") capabilities
            )
          );

        # One TOML per ninfer model; host/port/model-id come from the CLI so
        # llama-swap can hand the engine its assigned port.
        ninferEntry =
          name: model:
          let
            settings = model.settings.ninfer or { };
            configToml = pkgs.writeText "ninfer-${name}.toml" (
              lib.concatStringsSep "\n\n" [
                (toml.renderTomlTable "model" ({ path = rolePath model "model"; } // (settings.model or { })))
                (toml.renderTomlTable "engine" (settings.engine or { }))
                (toml.renderTomlTable "speculative" (settings.speculative or { }))
                (toml.renderTomlTable "vision" (settings.vision or { }))
              ]
            );
          in
          renderModelEntry {
            inherit name;
            cmd = "${pkgs.hdwlinux.ninfer}/bin/ninfer-serve --config ${configToml} --host 127.0.0.1 --port \${PORT} --model-id ${model.name}";
            # The resident group already pins it; ttl 0 keeps idle unloading
            # off it as well.
            ttl = 0;
          };

        llamaCppEntry =
          name: model:
          renderModelEntry {
            inherit name;
            # The old router's [*] preset kept batch-size at 1024 so the
            # load-time compute buffer stays small enough for 4B/7B models
            # beside the others; per-model settings still win.
            cmd = "${pkgs.hdwlinux.llama-cpp}/bin/llama-server -m ${rolePath model "model"} ${
              roleFlag model "mmproj" "--mmproj"
            } ${roleFlag model "draft" "--model-draft"} --host 127.0.0.1 --port \${PORT} ${
              renderFlags ({ batch-size = 1024; } // (model.settings."llama-cpp" or { }))
            }";
            capabilities = capabilityLines model;
          };

        # basalt serve finds its Python environment under the package's install
        # root; --health-loading 503 makes /health report load progress, which
        # is what llama-swap waits on.
        basaltEntry =
          name: model:
          renderModelEntry {
            inherit name;
            cmd = "${pkgs.hdwlinux.basalt}/bin/basalt serve ${rolePath model "model"} --host 127.0.0.1 --port \${PORT} --health-loading 503 ${
              renderFlags (model.settings.basalt or { })
            } ${lib.concatMapStringsSep " " (host: "--allowed-host ${host}") cfg.basaltAllowedHosts}";
          };

        entryFor =
          name: model:
          let
            backend = servingBackend model;
          in
          if backend == "ninfer" then
            ninferEntry name model
          else if backend == "basalt" then
            basaltEntry name model
          else
            llamaCppEntry name model;

        servedNames = map (model: model.name) (lib.attrValues servedModels);

        residentMembers = lib.filter (key: lib.elem key servedNames) (
          lib.unique (
            map (model: model.name) (
              lib.attrValues (lib.filterAttrs (_: model: lib.elem "ninfer" model.backends) models)
            )
            ++ cfg.residentModels
          )
        );

        retrievalMembers = lib.filter (key: lib.elem key servedNames) (
          lib.filter (key: !(lib.elem key residentMembers)) cfg.retrievalModels
        );

        swapMembers = lib.filter (
          key: !(lib.elem key residentMembers) && !(lib.elem key retrievalMembers)
        ) servedNames;

        yamlMembers =
          members:
          if members == [ ] then
            "          members: []"
          else
            "          members:\n" + lib.concatMapStringsSep "\n" (member: "            - ${member}") members;

        configText = lib.concatStringsSep "\n" (
          [
            "# Generated by hdwlinux.services.llama-swap; do not edit."
            "globalTTL: ${toString cfg.globalTTL}"
            "healthCheckTimeout: ${toString cfg.healthCheckTimeout}"
            "sendLoadingState: true"
            ""
            "routing:"
            "  router:"
            "    use: group"
            "    settings:"
            "      groups:"
            "        resident:"
            "          swap: false"
            "          exclusive: false"
            "          persistent: true"
            (yamlMembers residentMembers)
          ]
          ++ (
            if retrievalMembers == [ ] then
              [ ]
            else
              [
                # swap:false keeps the members loaded together (loading one
                # never evicts another); exclusive:true evicts them as a unit
                # when a chat model loads, and vice versa. persistent must
                # stay false or exclusive targets would leave them alone.
                "        retrieval:"
                "          swap: false"
                "          exclusive: true"
                "          persistent: false"
                (yamlMembers retrievalMembers)
              ]
          )
          ++ [
            "        chat:"
            "          swap: true"
            "          exclusive: true"
            (yamlMembers swapMembers)
            ""
          ]
          ++ (
            if servedNames == [ ] then
              [ "models: {}" ]
            else
              [ "models:" ]
              ++ map (
                attrName:
                let
                  model = models.${attrName};
                in
                entryFor model.name model
              ) (lib.attrNames servedModels)
          )
        );

        configYaml = pkgs.writeText "llama-swap.yaml" configText;
      in
      {
        options.hdwlinux.services.llama-swap = {
          host = lib.mkOption {
            description = "The listen address for llama-swap.";
            type = lib.types.str;
            default = "127.0.0.1";
          };

          port = lib.mkOption {
            description = "The TCP port for llama-swap.";
            type = lib.types.port;
            default = 9291;
          };

          globalTTL = lib.mkOption {
            description = "Seconds of inactivity before a non-resident model unloads; 0 never unloads on idle (swaps still evict).";
            type = lib.types.ints.unsigned;
            default = 0;
          };

          healthCheckTimeout = lib.mkOption {
            description = "Seconds llama-swap waits for an engine's /health before failing a load.";
            type = lib.types.ints.positive;
            default = 300;
          };

          residentModels = lib.mkOption {
            description = "Model IDs (an ai.llm model's name) that never swap out. ninfer-backend models are resident automatically.";
            type = lib.types.listOf lib.types.str;
            default = [ ];
          };

          retrievalModels = lib.mkOption {
            description = "Model IDs that load together in one swap:false group and swap out as a unit when an exclusive group (chat) loads; loading one never evicts another, and vice versa. For small, always-paired workloads — e.g. Hindsight's embedding + reranker, which are used together on every retain/recall.";
            type = lib.types.listOf lib.types.str;
            default = [ ];
          };

          basaltAllowedHosts = lib.mkOption {
            description = ''
              Host names Basalt's DNS-rebinding protection will also answer.
              llama-swap forwards the client's Host header to the engine, and
              Basalt binds to loopback, where it answers only loopback names
              by default — a request through the gateway (Host: the hostname
              clients use) would otherwise get a 403. List every non-loopback
              name a client legitimately reaches llama-swap by (gateway
              baseUrl host, LAN IPs; add tailnet names if it ever gets them).
            '';
            type = lib.types.listOf lib.types.str;
            default = [ ];
          };

          configText = lib.mkOption {
            description = "The generated llama-swap config, for inspection.";
            type = lib.types.str;
            readOnly = true;
            default = configText;
          };
        };

        config = lib.mkIf (config.hdwlinux.ai.llm.router == "llama-swap") {
          assertions = [
            {
              # A duplicate model name would render twice into the same YAML
              # mapping; the second key would silently shadow the first.
              assertion = (lib.length (lib.unique servedNames)) == (lib.length servedNames);
              message = "hdwlinux.services.llama-swap: served model names must be unique, got duplicates in ${builtins.toString servedNames}";
            }
            {
              # One engine per model: two backends would want two entries under
              # the same key.
              assertion = lib.all (model: (lib.length (lib.intersectLists model.backends engines)) <= 1) (
                lib.attrValues models
              );
              message = "hdwlinux.services.llama-swap: a model may list at most one of ${builtins.toString engines} as a backend";
            }
            {
              # Basalt answers only loopback Host names by default, and
              # llama-swap forwards the client's Host header — a non-loopback
              # deployment without an allowlist 403s every gateway request.
              assertion =
                cfg.host == "127.0.0.1"
                || cfg.basaltAllowedHosts != [ ]
                || lib.all (model: !(lib.elem "basalt" model.backends)) (lib.attrValues models);
              message = "hdwlinux.services.llama-swap: basalt models are served but the router is reachable beyond loopback; list the client-facing Host names in basaltAllowedHosts or Basalt's DNS-rebinding protection will reject them";
            }
          ];

          # The service runs as its own system user (the ninfer pattern): it
          # spawns the engines, so it needs the GPU grant and a writable home
          # for engine caches.
          users.users.llama-swap = {
            isSystemUser = true;
            group = "llama-swap";
            description = "llama-swap multi-engine router";
            home = "/var/lib/llama-swap";
            createHome = true;
            extraGroups = [ "video" ];
          };
          users.groups.llama-swap = { };

          networking.firewall.allowedTCPPorts = [ cfg.port ];

          systemd.services.llama-swap = {
            description = "llama-swap multi-engine model router";
            documentation = [ "https://github.com/mostlygeek/llama-swap" ];
            after = [ "network.target" ];
            wantedBy = [ "multi-user.target" ];
            serviceConfig = {
              User = "llama-swap";
              ExecStart = "${pkgs.llama-swap}/bin/llama-swap -config ${configYaml} -listen ${cfg.host}:${toString cfg.port}";
              Restart = "on-failure";
              RestartSec = 10;
              # Engines unload slowly (KV teardown, process exit); give the
              # stop path room before the SIGKILL.
              TimeoutStopSec = 120;
              KillSignal = "SIGTERM";
            };
          };
        };
      };
  };
}
