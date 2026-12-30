{
  config.substrate.modules.services.fermion = {
    tags = [ "service:ai:llm" ];

    nixos =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        cfg = config.hdwlinux.services.fermion;
        package = pkgs.hdwlinux.fermion;

        fermionModels = lib.filterAttrs (
          _: model: lib.elem "fermion" model.backends
        ) config.hdwlinux.ai.llm.models;

        fermionModelNames = builtins.attrNames fermionModels;

        # `fermion serve` keeps one resident model, so zero models means no
        # service and more than one is an evaluation error, not a silent no-op.
        servedAttr =
          if fermionModelNames == [ ] then
            null
          else if builtins.length fermionModelNames > 1 then
            throw "hdwlinux.services.fermion: fermion serve loads one resident model, but ${builtins.toString fermionModelNames} are configured"
          else
            lib.head fermionModelNames;

        servedModel = if servedAttr == null then null else config.hdwlinux.ai.llm.models.${servedAttr};

        # Stage the model's files (weights, draft head) read-only in the store
        # and point the runtime at them via FERMION_MODEL_DIR; with
        # HF_HUB_OFFLINE=1 the server never reaches the network.
        modelDir = pkgs.linkFarm "fermion-models" (
          lib.flatten (
            lib.mapAttrsToList (_: model: map (file: { inherit (file) name path; }) model.paths) fermionModels
          )
        );

        # settings.fermion keys map 1:1 onto `fermion serve` flags.
        renderFlag =
          name: value:
          if builtins.isBool value then
            (if value then "--${name}" else "")
          else
            "--${name} ${toString value}";

        fermionSettings = if servedModel == null then { } else servedModel.settings.fermion or { };
        settingFlags = lib.concatStringsSep " " (lib.mapAttrsToList renderFlag fermionSettings);
      in
      {
        options.hdwlinux.services.fermion = {
          host = lib.mkOption {
            description = "The host address for the fermion server.";
            type = lib.types.str;
            default = "127.0.0.1";
          };

          port = lib.mkOption {
            description = "The TCP port for the fermion server.";
            type = lib.types.port;
            default = 9294;
          };
        };

        config = lib.mkIf (servedModel != null) {
          # The service runs as its own system user rather than a login account:
          # the inference server needs no home beyond its cache directory, and
          # GPU access is the standard video-group grant (the ninfer pattern).
          users.users.fermion = {
            isSystemUser = true;
            group = "fermion";
            description = "Fermion inference server";
            home = "/var/lib/fermion";
            createHome = true;
            extraGroups = [ "video" ];
          };

          users.groups.fermion = { };

          networking.firewall.allowedTCPPorts = [ cfg.port ];

          systemd.services.fermion = {
            description = "Fermion inference server";
            documentation = [ "https://www.fermionresearch.com/docs/serve/" ];
            after = [ "network.target" ];
            wantedBy = [ "multi-user.target" ];
            serviceConfig = {
              User = "fermion";
              Environment = [
                "FERMION_MODEL_DIR=${modelDir}"
                "HF_HUB_OFFLINE=1"
              ];
              ExecStart = "${package}/bin/fermion serve ${servedModel.name} --host ${cfg.host} --port ${toString cfg.port} --served-model-name ${servedModel.name} ${settingFlags}";
              Restart = "on-failure";
              RestartSec = 30;
              TimeoutStopSec = 60;
              KillSignal = "SIGINT";
            };
          };
        };
      };
  };
}
