{ lib, ... }:
let
  userOption = lib.types.submodule (
    { config, ... }:
    {
      options = {
        name = lib.mkOption {
          description = "The name to use for the user account.";
          type = lib.types.str;
        };
        fullName = lib.mkOption {
          type = lib.types.str;
          description = "The full name of the user.";
        };
        email = lib.mkOption {
          type = lib.types.str;
          description = "The email of the user.";
        };
        publicKey = lib.mkOption {
          type = lib.types.str;
          description = "The public key for the user.";
        };
        homeDirectory = lib.mkOption {
          description = "The user's home directory.";
          type = lib.types.str;
          default = "/home/${config.name}";
        };
      };
    }
  );
in
{
  config.substrate.modules.users = {
    tags = [ "core:base" ];
    homeManager =
      { config, lib, ... }:
      {
        options.hdwlinux.user = lib.mkOption {
          description = "User information for home-manager configuration.";
          type = userOption;
        };

        config = {
          home = {
            username = lib.mkDefault config.hdwlinux.user.name;
            homeDirectory = lib.mkDefault config.hdwlinux.user.homeDirectory;
            file.".ssh/id_rsa.pub".text = config.hdwlinux.user.publicKey;
            # /run/wrappers/bin first: non-login shells (e.g. herdr-app panes)
            # never source the set-environment script that prepends it, so
            # sudo would resolve to the non-setuid store binary instead of
            # the setuid wrapper.
            sessionPath = [
              "/run/wrappers/bin"
              "$HOME/.local/bin"
            ];
          };
        };
      };
  };
}
