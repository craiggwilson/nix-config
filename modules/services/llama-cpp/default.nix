{
  config.substrate.modules.services.llama-cpp = {
    tags = [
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
        cfg = config.hdwlinux.services.llama-cpp;
        pins = import ../../../lib/pins.nix;

        # Built from pinned upstream source rather than a prebuilt third-party
        # binary. Tag b13559 (Dec 20 2026) carries everything wintersteel serves
        # through this router — Gemma 4, LFM3, Qwen3 embedding/reranker, and
        # Muse Glimmer 1.5 (muse-glimmer model plus the mtmd muse-glimmer-1.5
        # vision/video projector from upstream PR #35153) with its DFlash-2
        # drafter — as well as the multi-model router (--models-preset, LRU
        # margin eviction, kv-unified-per-slot) and --fit that the presets
        # below rely on. Mirrors packages/ninfer.nix; the first build compiles
        # the CUDA kernels on the Spark (tens of minutes, once, then cached).
        cuda = pkgs.cudaPackages.cudatoolkit;
        package = pkgs.stdenv.mkDerivation {
          pname = "llama-cpp";
          version = pins.llama-cpp.version;

          src = pkgs.fetchFromGitHub {
            inherit (pins.llama-cpp)
              owner
              repo
              rev
              hash
              ;
          };

          strictDeps = true;
          nativeBuildInputs = [
            pkgs.cmake
            pkgs.makeWrapper
            pkgs.ninja
            pkgs.pkg-config
            cuda
          ];
          buildInputs = [ cuda ];

          configurePhase = ''
            runHook preConfigure
            cmake -S . -B build \
              -G Ninja \
              -DCMAKE_BUILD_TYPE=Release \
              -DGGML_CUDA=ON \
              -DCMAKE_CUDA_ARCHITECTURES=121 \
              -DBUILD_SHARED_LIBS=OFF \
              -DLLAMA_CURL=OFF \
              -DBUILD_TESTING=OFF
            runHook postConfigure
          '';

          buildPhase = ''
            runHook preBuild
            cmake --build build --parallel "$NIX_BUILD_CORES" --target llama-server
            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall
            install -Dm755 \
              "$(find build -type f -name llama-server -perm -u+x | head -1)" \
              "$out/bin/llama-server"
            # Only the NVIDIA driver's libcuda lives outside the nix store;
            # CUDA runtime libs resolve through rpath.
            # wrapProgram, not the hook's makeWrapper (which wants
            # EXECUTABLE OUT_PATH ARGS, not flag-style arguments).
            wrapProgram "$out/bin/llama-server" \
              --prefix LD_LIBRARY_PATH : "/run/opengl-driver/lib"
            runHook postInstall
          '';

          meta = {
            description = "LLM inference server, built from pinned upstream llama.cpp source";
            homepage = "https://github.com/ggml-org/llama.cpp";
            license = lib.licenses.mit;
            mainProgram = "llama-server";
            platforms = [ "aarch64-linux" ];
          };
        };

        llamaCppModels = lib.filterAttrs (
          _: model: lib.elem "llama-cpp" model.backends
        ) config.hdwlinux.ai.llm.models;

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

        config = {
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
