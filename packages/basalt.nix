{
  substrate.packages.basalt =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
      cuda = pkgs.cudaPackages.cudatoolkit;

      # `basalt serve` runs serve/ as a Python module and finds the interpreter
      # at <install root>/.venv/bin/python, falling back to python3 on PATH.
      # The release archive ships no environment, so build the dependency set
      # from pyproject.toml with Nix and stage it where the engine looks.
      # Versions track uv.lock loosely (numpy 2.5.5 vs the lock's 2.5.3); the
      # server uses none of these at a version-specific API.
      python = pkgs.python313.withPackages (
        ps: with ps; [
          jinja2
          markupsafe
          numpy
          pillow
          psutil
          pypdf
          pyyaml
          regex
          tqdm
        ]
      );

      # The engine links cuBLAS 13 (libcublas.so.13, libcublasLt.so.13); the
      # archive's binaries also want a newer libstdc++ than an older baseline
      # provides, FFmpeg for video input, and the host driver's libcuda, which
      # lives outside the store.
      libraryPath = lib.makeLibraryPath (
        [
          cuda
          pkgs.ffmpeg
          pkgs.stdenv.cc.cc.lib
        ]
        ++ lib.optionals (builtins.hasAttr "libcublas" pkgs.cudaPackages) [
          pkgs.cudaPackages.libcublas
        ]
      );
    in
    pkgs.stdenv.mkDerivation {
      pname = "basalt";
      version = pins.basalt.version;

      src = pkgs.fetchurl {
        inherit (pins.basalt) url hash;
      };

      nativeBuildInputs = [ pkgs.makeWrapper ];

      installPhase = ''
        runHook preInstall
        # The archive extracts a single top-level directory. The engine finds
        # its install root as the directory above bin/, so keep that shape and
        # stage the Python environment inside it.
        install -d "$out/libexec/basalt"
        # unpackPhase cd's into the archive's single top-level directory, so
        # the contents are the CWD; a basalt-* glob would match nothing there.
        cp -a . "$out/libexec/basalt/"
        rm -rf "$out/libexec/basalt/docs"
        install -d "$out/libexec/basalt/.venv/bin"
        ln -s ${python}/bin/python "$out/libexec/basalt/.venv/bin/python"
        install -d "$out/bin"
        makeWrapper "$out/libexec/basalt/bin/basalt" "$out/bin/basalt" \
          --prefix LD_LIBRARY_PATH : "${libraryPath}:/run/opengl-driver/lib"
        runHook postInstall
      '';

      passthru.python = python;

      meta = {
        description = "Blackwell-native inference engine (Muse Glimmer, Gemma 4, Qwen4, and more)";
        homepage = "https://github.com/jesdga95/basalt";
        license = lib.licenses.mit;
        mainProgram = "basalt";
        platforms = [ "aarch64-linux" ];
      };
    };
}
