_:
let
  types = import ../../../lib/types.nix;
in
{
  config.substrate.modules.ai.llm = {
    tags = [ "service:ai:llm" ];

    nixos =
      {
        lib,
        pkgs,
        ...
      }:
      let
        fileType = types.file lib;

        fetchModelFiles =
          model:
          let
            filePaths = lib.map (f: {
              inherit (f) name;
              inherit (f) role;
              path = pkgs.fetchurl {
                inherit (f) name url sha256;
              };
            }) model.files;

            linkFarmDir = pkgs.linkFarm "model-${lib.replaceStrings [ ":" ] [ "-" ] model.name}" filePaths;
          in
          lib.map (x: {
            inherit (x) name role;
            path = "${linkFarmDir}/${x.name}";
          }) filePaths;
      in
      {
        options.hdwlinux.ai.llm = {
          models = lib.mkOption {
            description = "The models that should be available locally.";
            type = lib.types.attrsOf (
              lib.types.submodule (
                { name, config, ... }:
                {
                  options = {
                    name = lib.mkOption {
                      description = "The configured model ID.";
                      type = lib.types.str;
                      default = name;
                    };
                    type = lib.mkOption {
                      description = "Artifact format and loader family: GGUF for llama.cpp, .ninfer for NInfer, Fermion's packed .weights for the fermion runtime, or a .basalt pack for Basalt.";
                      type = lib.types.enum [
                        "gguf"
                        "ninfer"
                        "fermion"
                        "basalt"
                      ];
                    };
                    backends = lib.mkOption {
                      description = "Inference services that may load this model. An empty list keeps the model listed but neither downloads nor serves it.";
                      type = lib.types.listOf (
                        lib.types.enum [
                          "llama-cpp"
                          "ninfer"
                          "fermion"
                          "basalt"
                        ]
                      );
                      default = [ "llama-cpp" ];
                    };
                    categories = lib.mkOption {
                      description = "Alias categories this model should be used for (e.g., coding, reasoning, small).";
                      type = lib.types.listOf lib.types.str;
                      default = [ ];
                    };
                    priority = lib.mkOption {
                      description = "Relative preference when more than one model matches the same alias category.";
                      type = lib.types.int;
                      default = 0;
                    };
                    settings = lib.mkOption {
                      type = lib.types.attrsOf lib.types.anything;
                      default = { };
                    };
                    files = lib.mkOption {
                      description = "Model files to download.";
                      type = lib.types.listOf fileType;
                    };
                    paths = lib.mkOption {
                      description = "The paths of the downloaded files.";
                      readOnly = true;
                      type = lib.types.listOf (lib.types.attrsOf lib.types.str);
                      default = fetchModelFiles config;
                    };
                  };
                }
              )
            );
            default = { };
          };

          router = lib.mkOption {
            description = ''
              How served models reach clients: "direct" runs one service per
              engine (the llama-cpp models router, ninfer-serve, fermion);
              "llama-swap" hands the engines llama-swap manages (llama-cpp,
              ninfer, basalt) to a single on-demand router. Fermion is not
              router-managed and always runs directly.
            '';
            type = lib.types.enum [
              "direct"
              "llama-swap"
            ];
            default = "direct";
          };
        };
      };
  };
}
