# Tasks: add-fermion-neutrino2

## 1. Package

- [x] 1.1 Inspect the fermion-research 0.3.41 cp314 wheel: serve-path imports,
      model-dir resolution (`FERMION_MODEL_DIR`, magic bytes, pinned shas),
      dlopen'd libraries (`libcublas.so.12/.13`, `libcuda.so.1`, no RPATH)
- [x] 1.2 Add `packages/fermion.nix`: plain derivation unzipping the pinned wheel
      (a zip) with a launcher script; `numpy`/`jinja2`/`tokenizers` via
      `python3.withPackages`; unpacked `nvidia-cublas-cu12` wheel; `fermion`
      wrapped with `LD_LIBRARY_PATH` (cuBLAS + `/run/opengl-driver/lib`)

## 2. Registry and service

- [x] 2.1 Retag `modules/ai/llm/default.nix` to `service:ai:models`; extend
      `type`/`backends` enums with `fermion`
- [x] 2.2 Add `modules/services/fermion/default.nix` (tag `service:ai:fermion`):
      system user, `FERMION_MODEL_DIR` linkFarm, `HF_HUB_OFFLINE=1`, exactly-one
      model guard, `settings.fermion` → serve flags
- [x] 2.3 Add `modules/ai/llm/blackflame.nix`: Neutrino-2 server weights + draft
      head, sha256-pinned; `ctx = "32k"`, `kv = "auto"`
- [x] 2.4 Tag wiring: `service:ai:fermion` + `service:ai:models` in
      `flake.nix` definitions with implications; `service:ai:fermion` and
      `allowUnfree` on blackflame

## 3. Verify

- [x] 3.1 Record per-host baseline (units, `hdwlinux.ai`, model names)
- [x] 3.2 Post-change evaluation diff: blackflame gains option/model/unit;
      wintersteel/unsouled/minimal unchanged
- [x] 3.3 Build the package and the blackflame toplevel
- [x] 3.4 Smoke: `fermion doctor`, serve against staged weights, OpenAI chat
      completion, `nvidia-smi` VRAM/decode measurement
