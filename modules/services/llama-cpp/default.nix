{
  config.substrate.modules.services.llama-cpp = {
    tags = [ "service:ai:llm" ];

    nixos =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        cfg = config.hdwlinux.services.llama-cpp;
        # The derivation lives in packages/llama-cpp.nix so the llama-swap
        # router can start the same binary per model.
        package = pkgs.hdwlinux.llama-cpp;

        llamaCppModels = lib.filterAttrs (
          _: model: lib.elem "llama-cpp" model.backends
        ) config.hdwlinux.ai.llm.models;

        directMode = config.hdwlinux.ai.llm.router == "direct";
        hasLlamaCppModels = llamaCppModels != { };

        presets = {
          "*" = {
            # Keep the load-time compute buffer small enough to fit 4B/7B models on GPU.
            batch-size = 1024;
          };
        }
        // lib.mapAttrs (
          _n: v:
          {
            model = (lib.findFirst (f: f.role == "model") (lib.head v.paths) v.paths).path;
          }
          // lib.optionalAttrs (lib.any (f: f.role == "mmproj") v.paths) {
            mmproj = (lib.findFirst (f: f.role == "mmproj") null v.paths).path;
          }
          // lib.optionalAttrs (lib.any (f: f.role == "draft") v.paths) {
            model-draft = (lib.findFirst (f: f.role == "draft") null v.paths).path;
          }
          // (v.settings.llama-cpp or { })
        ) llamaCppModels;

        modelsIni = pkgs.writeText "llama-cpp-models.ini" (lib.generators.toINI { } presets);
      in
      {
        options.hdwlinux.services.llama-cpp = {
          host = lib.mkOption {
            description = "The host for llama-server.";
            type = lib.types.str;
            default = "127.0.0.1";
          };
          port = lib.mkOption {
            description = "The port for llama-server.";
            type = lib.types.int;
            default = 9292;
          };
        };

        config = lib.mkIf (directMode && hasLlamaCppModels) {
          # The service runs as its own system user rather than a login account:
          # the inference server needs no home, no linger, and no access beyond
          # the model files it reads from the world-readable Nix store. The
          # `video` group is the standard GPU access grant (see the dgx-spark
          # template). The user must not be nix-trusted.
          users.users.llama-cpp = {
            isSystemUser = true;
            group = "llama-cpp";
            description = "LLaMA C++ inference server";
            home = "/var/lib/llama-cpp";
            createHome = true;
            extraGroups = [ "video" ];
          };

          users.groups.llama-cpp = { };

          networking.firewall.allowedTCPPorts = [ cfg.port ];

          systemd.services.llama-cpp = {
            description = "LLaMA C++ server";
            documentation = [ "https://github.com/ggml-org/llama.cpp/blob/master/tools/server/README.md" ];
            after = [ "network.target" ];
            wantedBy = [ "multi-user.target" ];
            serviceConfig = {
              User = "llama-cpp";
              Type = "idle";
              # Keep 16 GiB available for the OS and non-LLM work while caching models.
              ExecStart = "${package}/bin/llama-server --host ${cfg.host} --port ${lib.toString cfg.port} --models-preset ${modelsIni} --models-max 4 --models-memory-margin 16384";
              Restart = "on-failure";
              RestartSec = 300;
              TimeoutStopSec = 60;
              KillSignal = "SIGINT";
            };
          };
        };
      };
  };
}
