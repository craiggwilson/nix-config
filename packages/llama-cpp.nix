{
  substrate.packages.llama-cpp =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;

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
    in
    pkgs.stdenv.mkDerivation {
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
}
