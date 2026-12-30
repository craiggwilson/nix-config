{
  config.substrate.modules.services.ninfer = {
    tags = [ "service:ai:llm" ];

    nixos =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        cfg = config.hdwlinux.services.ninfer;
        package = pkgs.hdwlinux.ninfer;
        toml = import ../../../lib/toml.nix { inherit lib; };

        ninferModels = lib.filterAttrs (
          _: model: lib.elem "ninfer" model.backends
        ) config.hdwlinux.ai.llm.models;
        ninferModelNames = builtins.attrNames ninferModels;
        directMode = config.hdwlinux.ai.llm.router == "direct";

        # ninfer-serve keeps one resident model, so direct mode serves exactly
        # one. Zero models means no service; the router has no such limit and
        # turns this service off anyway.
        servedAttr =
          if !directMode || ninferModelNames == [ ] then
            null
          else if builtins.length ninferModelNames > 1 then
            throw "hdwlinux.services.ninfer: ninfer-serve loads one resident model, but ${builtins.toString ninferModelNames} are configured with the ninfer backend"
          else
            lib.head ninferModelNames;

        servedModel = if servedAttr == null then null else config.hdwlinux.ai.llm.models.${servedAttr};
        modelSettings = if servedModel == null then { } else servedModel.settings.ninfer or { };

        serverConfig =
          if servedModel == null then
            null
          else
            let
              modelFile =
                (lib.findFirst (file: file.role == "model") (lib.head servedModel.paths) servedModel.paths).path;
            in
            pkgs.writeText "ninfer.toml" (
              lib.concatStringsSep "\n\n" [
                (toml.renderTomlTable "model" ({ path = modelFile; } // (modelSettings.model or { })))
                (toml.renderTomlTable "engine" (modelSettings.engine or { }))
                (toml.renderTomlTable "speculative" (modelSettings.speculative or { }))
                (toml.renderTomlTable "vision" (modelSettings.vision or { }))
                (toml.renderTomlTable "server" {
                  inherit (cfg) host;
                  inherit (cfg) port;
                  # Public API alias; empty would fall back to the artifact metadata.
                  model_id = servedModel.name;
                })
              ]
            );
      in
      {
        options.hdwlinux.services.ninfer = {
          host = lib.mkOption {
            description = "The host address for ninfer-serve.";
            type = lib.types.str;
            default = "127.0.0.1";
          };

          port = lib.mkOption {
            description = "The TCP port for ninfer-serve.";
            type = lib.types.port;
            default = 9293;
          };
        };

        config = lib.mkIf (servedModel != null) {
          environment.systemPackages = [ package ];

          # The service runs as its own system user rather than a login
          # account: the inference server needs no home, no linger, and no
          # access beyond the model files it reads from the world-readable Nix
          # store. The `video` group is the standard GPU access grant; the user
          # must not be nix-trusted.
          users.users.ninfer = {
            isSystemUser = true;
            group = "ninfer";
            description = "NInfer inference server";
            home = "/var/lib/ninfer";
            createHome = true;
            extraGroups = [ "video" ];
          };
          users.groups.ninfer = { };

          networking.firewall.allowedTCPPorts = [ cfg.port ];

          systemd.services.ninfer = {
            description = "NInfer inference server";
            after = [ "network.target" ];
            wantedBy = [ "multi-user.target" ];
            serviceConfig = {
              User = "ninfer";
              ExecStart = "${package}/bin/ninfer-serve --config ${serverConfig}";
              Restart = "on-failure";
              RestartSec = 10;
              TimeoutStopSec = 60;
              KillSignal = "SIGINT";
            };
          };
        };
      };
  };
}
