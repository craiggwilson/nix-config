{
  config.substrate.modules.services.ninfer = {
    tags = [
      "host:wintersteel"
      "service:ai:llm"
    ];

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
        model = config.hdwlinux.ai.llm.models."Qwen4-35B-A3B-NInfer";
        modelFile = (lib.findFirst (file: file.role == "model") (lib.head model.paths) model.paths).path;
        modelSettings = model.settings.ninfer or { };

        # shortcut: renders scalar key/value tables only; nested tables would need a real TOML serializer.
        renderTomlValue =
          value:
          if builtins.isBool value then
            (if value then "true" else "false")
          else if builtins.isString value then
            "\"${value}\""
          else
            toString value;

        renderTomlTable =
          name: entries:
          "[${name}]\n"
          + lib.concatStringsSep "\n" (
            lib.mapAttrsToList (key: value: "${key} = ${renderTomlValue value}") entries
          );

        serverConfig = pkgs.writeText "ninfer.toml" (
          lib.concatStringsSep "\n\n" [
            (renderTomlTable "model" ({ path = modelFile; } // (modelSettings.model or { })))
            (renderTomlTable "engine" (modelSettings.engine or { }))
            (renderTomlTable "speculative" (modelSettings.speculative or { }))
            (renderTomlTable "vision" (modelSettings.vision or { }))
            (renderTomlTable "server" {
              inherit (cfg) host;
              inherit (cfg) port;
              # Public API alias; empty would fall back to the artifact metadata.
              model_id = model.name;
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

        config = {
          environment.systemPackages = [ package ];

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
            description = "NInfer Qwen4 inference server";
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
