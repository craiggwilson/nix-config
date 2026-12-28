{
  lib,
  config,
  inputs,
  ...
}:
let
  substrateConfig = config;

  # Escape a value for inclusion in the generated Nix source.
  nixEscape = value: builtins.replaceStrings [ "\\" "\"" "\${" ] [ "\\\\" "\\\"" "\\\${" ] value;

  # panix evaluates its config file as a Nix module, so render the fleet as
  # Nix source instead of the YAML that panix <= 0.13 accepted.
  toNix =
    indent:
    let
      pad = depth: lib.concatStrings (lib.genList (_: "  ") depth);
    in
    value:
    if lib.isAttrs value then
      if value == { } then
        "{ }"
      else
        let
          entries = lib.mapAttrsToList (
            name: entry: "${pad (indent + 1)}\"${nixEscape name}\" = ${toNix (indent + 1) entry};"
          ) value;
        in
        "{\n${lib.concatStringsSep "\n" entries}\n${pad indent}}"
    else if lib.isList value then
      "[ ${lib.concatStringsSep " " (map (toNix indent) value)} ]"
    else if lib.isString value then
      "\"${nixEscape value}\""
    else if lib.isBool value then
      (if value then "true" else "false")
    else if lib.isInt value then
      toString value
    else
      throw "panix config: unsupported value type";

  mkPanixConfig =
    { substrate, domain }:
    let
      systemHosts = lib.filterAttrs (
        _: hostcfg: !hostcfg.usersOnly && hostcfg.users != [ ]
      ) substrate.hosts;

      fqdn = hostname: lib.optionalString (domain != "") "${hostname}.${domain}";

      # Every host builds its closure on the target machine itself.
      mkHost = hostname: {
        buildOn = hostname;
        machines.${hostname}.ssh = {
          hostname = fqdn hostname;
          identityFile = "~/.ssh/deploy_ed25519";
          username = "deploy";
        };
      };
    in
    {
      # panix 0.14 unified its config schema onto camelCase (JSON v2) and
      # rejects the snake_case names panix <= 0.13 used.
      flags = {
        activationMode.allTypes = "test";

        # "none" keeps every target remote, including the machine generating
        # this config; 0.14's default (the runtime hostname) would make that
        # machine's buildOn a validation error.
        localMachineHostname = "none";

        runtime.sshReachabilityTimeout = "10s";
      };

      fleet = {
        nix-config = {
          nixosConfigurations = lib.mapAttrs (hostname: _: mkHost hostname) systemHosts;
        };
      };
    };
in
{
  config.substrate.modules.programs.panix = {
    tags = [ "capability:deploy" ];

    nixos =
      { pkgs, ... }:
      {
        environment.systemPackages = [ inputs.panix.packages.${pkgs.stdenv.hostPlatform.system}.default ];
      };

    homeManager =
      { config, ... }:
      let
        domain = config.hdwlinux.networking.domain;
      in
      {
        xdg.configFile."panix/panix.nix".text = toNix 0 (mkPanixConfig {
          inherit (substrateConfig) substrate;
          inherit domain;
        });

        home.sessionVariables.PANIX_CONFIG = "${config.xdg.configHome}/panix/panix.nix";
      };
  };
}
