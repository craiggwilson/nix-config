{
  substrate.packages.fermion =
    { lib, pkgs, ... }:
    let
      pins = import ../lib/pins.nix;
      version = pins.fermion-research.version;

      # Fermion ships per-interpreter platform wheels whose compiled kernels must
      # match the interpreter's ABI; this flake's Python is 3.14, so pin the
      # cp314 manylinux x86_64 wheel.
      fermionWheel = pkgs.fetchurl {
        inherit (pins.fermion-research) url hash;
      };

      # The GPU engine dlopens libcublas.so.12/.13 and libcuda.so.1 with no RPATH.
      # libcuda comes from the host driver at runtime (the wrapper adds
      # /run/opengl-driver/lib, the ninfer pattern); cuBLAS is shipped the way pip
      # installs it — Fermion's own pinned dependency (>=12.6,<13) — because
      # nixpkgs' cudaPackages.libcublas is a metadata-only stub and the toolkit
      # tracks nixpkgs' CUDA version instead. libcublas.so.12 links against
      # libcublasLt.so.12, so the Lt library is required even though the engine
      # itself only calls cuBLAS v2; the dist-info lets importlib.metadata
      # resolve the distribution exactly as a pip install would.
      cublas = pkgs.stdenv.mkDerivation {
        pname = "nvidia-cublas-cu12";
        version = pins.nvidia-cublas-cu12.version;

        src = pkgs.fetchurl {
          inherit (pins.nvidia-cublas-cu12) url hash;
        };

        nativeBuildInputs = [ pkgs.unzip ];

        # stdenv cannot unpack a wheel; installPhase unzips the one library.
        dontUnpack = true;
        dontConfigure = true;
        dontBuild = true;

        installPhase = ''
          runHook preInstall
          unzip -q "$src" \
            "nvidia/cublas/lib/libcublas.so.12" \
            "nvidia/cublas/lib/libcublasLt.so.12" \
            "nvidia/cublas/lib/libnvblas.so.12" \
            "nvidia_cublas_cu12-12.9.3.13.dist-info/*" \
            -d "$out"
          runHook postInstall
        '';

        meta = {
          description = "NVIDIA cuBLAS 12 runtime for the fermion GPU engine";
          # NVIDIA proprietary EULA; distributed as Fermion's own pip dependency.
          license = lib.licenses.unfree;
          platforms = [ "x86_64-linux" ];
        };
      };

      # Only what the LLM serve path imports: the wheel's _neutrino2 runtime
      # needs numpy, jinja2 (chat template) and tokenizers. The wheel's declared
      # speech extras (torch, transformers, soundfile, scipy), huggingface_hub
      # and the rest of its METADATA are deliberately not shipped: weights are
      # pre-staged read-only in the Nix store and the service sets
      # HF_HUB_OFFLINE=1, so every download path is dead (verified lazy/guarded
      # in the wheel source). This is also why the package is a plain
      # stdenv derivation rather than buildPythonPackage, whose runtime-deps
      # hook would enforce Fermion's full METADATA against this pruning; the
      # generated `collider`/`phonon` scripts are likewise not installed.
      python = pkgs.python3.withPackages (
        ps: with ps; [
          jinja2
          numpy
          tokenizers
        ]
      );

      package = pkgs.stdenv.mkDerivation {
        pname = "fermion-research";
        inherit version;

        src = fermionWheel;

        nativeBuildInputs = [
          pkgs.makeWrapper
          pkgs.unzip
        ];

        dontUnpack = true;
        dontConfigure = true;
        dontBuild = true;

        installPhase = ''
          runHook preInstall

          # A wheel is a zip: fermion/ and its dist-info land at the $out root,
          # which the launcher and PYTHONPATH below put on sys.path.
          unzip -q "$src" -d "$out"

          cat > "$out/fermion-launch.py" <<'PY'
          import sys

          from fermion.cli import main

          sys.exit(main())
          PY

          mkdir -p "$out/bin"
          # The cublas root joins PYTHONPATH so the engine's loader can resolve
          # the nvidia.cublas namespace package and its dist-info, the way a pip
          # install would; LD_LIBRARY_PATH covers the plain-soname dlopen path.
          makeWrapper "${python}/bin/python3" "$out/bin/fermion" \
            --prefix PYTHONPATH : "$out" \
            --prefix PYTHONPATH : "${cublas}" \
            --prefix LD_LIBRARY_PATH : "${cublas}/nvidia/cublas/lib:/run/opengl-driver/lib" \
            --add-flags "$out/fermion-launch.py"

          runHook postInstall
        '';

        meta = {
          description = "Fermion Research runtime: Neutrino-2 chat, Studio UI and OpenAI-compatible API";
          homepage = "https://www.fermionresearch.com/";
          # Apache-2.0 AND Fermion Community License 1.1: free for research,
          # education and personal use; larger companies need a Fermion license.
          license = lib.licenses.unfree;
          mainProgram = "fermion";
          platforms = [ "x86_64-linux" ];
        };
      };
    in
    package;
}
