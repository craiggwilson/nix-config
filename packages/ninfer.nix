{
  substrate.packages.ninfer =
    { lib, pkgs, ... }:
    let
      cuda = pkgs.cudaPackages.cudatoolkit;
      rev = "dc60e8e94c3562386389b3ded024223e7000ffd1";
    in
    pkgs.stdenv.mkDerivation {
      pname = "ninfer";
      version = "unstable-2026-12-10";

      src = pkgs.fetchFromGitHub {
        owner = "Neroued";
        repo = "ninfer";
        inherit rev;
        hash = "sha256-mVhOHklZs6gLrV1dQ9NEjXoZQZax8KRLqK8VJM3kg1s=";
      };

      __structuredAttrs = true;
      strictDeps = true;

      nativeBuildInputs = [
        pkgs.cmake
        pkgs.makeWrapper
        pkgs.ninja
        pkgs.pkg-config
        cuda
      ];

      buildInputs = [
        pkgs.curl.dev
        pkgs.ffmpeg.dev
        pkgs.hwloc.dev
        pkgs.libjpeg.dev
        pkgs.liburing.dev
        cuda
      ];

      configurePhase = ''
        runHook preConfigure
        cmake --preset dgx-spark-release
        runHook postConfigure
      '';

      buildPhase = ''
        runHook preBuild
        cmake --build build/dgx-spark-release --parallel "$NIX_BUILD_CORES"
        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall
        install -d "$out/bin" "$out/libexec/ninfer/apps" "$out/libexec/ninfer/lib"
        for app in ninfer ninfer-serve ninfer-perplexity; do
          cp "build/dgx-spark-release/apps/$app" "$out/libexec/ninfer/apps/$app"
          # Keep the host NVIDIA driver ahead of the toolkit's stub libcuda.
          makeWrapper "$out/libexec/ninfer/apps/$app" "$out/bin/$app" \
            --prefix LD_LIBRARY_PATH : /run/opengl-driver/lib
        done
        cp -a build/dgx-spark-release/lib/. "$out/libexec/ninfer/lib/"
        runHook postInstall
      '';

      meta = {
        description = "Native CUDA inference engine for selected large language models";
        homepage = "https://github.com/Neroued/ninfer";
        license = lib.licenses.asl20;
        mainProgram = "ninfer-serve";
        platforms = [ "aarch64-linux" ];
      };
    };
}
