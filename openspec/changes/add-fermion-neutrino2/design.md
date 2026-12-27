# Design: add-fermion-neutrino2

## D1 — Packaging: pinned wheel, serve-path imports only, plain derivation

`fermion-research` ships per-interpreter platform wheels (cp310–cp315); this
flake's Python is 3.14, so the package pins the cp314 manylinux x86_64 wheel
(sha256-verified via `fetchurl`) and unzips it — a wheel is a zip — into the
store, matching the repo's plain-`stdenv.mkDerivation` packaging convention
(ninfer, llama.cpp). The compiled kernel extensions match the interpreter ABI.

The wheel's declared dependencies include the speech stack (torch, transformers,
soundfile, scipy) and `huggingface_hub`. Inspection of the wheel source shows the
LLM serve path imports only `numpy`, `jinja2` (chat template) and `tokenizers`,
all present in nixpkgs and provided through `python3.withPackages`.
`huggingface_hub` is used only inside the download path and a background
download-count ping, both lazy and guarded by `try/except`; with weights
pre-staged (D2) and `HF_HUB_OFFLINE=1` set by the service, those paths are dead,
so the dependency is omitted deliberately. Because the pruning is deliberate,
the package is *not* a `buildPythonPackage`: its runtime-deps hook enforces the
wheel's full METADATA and fails the build over the omitted declarations. The
`collider`/`phonon` console scripts are not installed; the service does not use
them.

## D2 — Weights: staged in the store, runtime never downloads

The model is declared like any registry model: `files` with HuggingFace repo,
filename and sha256 (the same hashes fermion's `profiles.py` pins:
`6829da98…` server, `944a3108…` draft head). The existing `types.file` machinery
fetches them read-only; the service stages every fermion model's paths into one
`linkFarm` and points `FERMION_MODEL_DIR` at it. `ensure_weights` finds the files
by name and magic bytes (`FERMV510` / `FERMSPC1`) and skips downloading.
Tokenizer, chat template and config ship inside the wheel
(`_neutrino2/tokenizer/`), so nothing else needs staging.

## D3 — cuBLAS and the driver: wrapper-supplied, no RPATH in the engine

`readelf` on `libneutrino2_gpu.so` shows NEEDED only on system libraries; the
engine dlopens `libcublas.so.12`/`libcublas.so.13` and `libcuda.so.1` with no
RPATH. The wrapper therefore puts `/run/opengl-driver/lib` (host driver, the
ninfer pattern) and an unpacked `nvidia-cublas-cu12` wheel on `LD_LIBRARY_PATH`.
The cuBLAS wheel is Fermion's own pinned pip dependency (>=12.6,<13); nixpkgs'
`cudaPackages.libcublas` is a metadata-only stub and the toolkit's version
tracks nixpkgs' CUDA rather than Fermion's range, so the wheel pip would install
is shipped instead. A first smoke run pinned down the loader's exact needs:
`libcublas.so.12` has `libcublasLt.so.12` as a NEEDED dependency — dlopen fails
without it even though the engine itself only calls cuBLAS v2 symbols — so the
derivation extracts cublas, Lt, the small nvblas wrapper and the wheel's
dist-info; and because the engine's loader may look for the pip distribution
first, the cublas root also joins the launcher's `PYTHONPATH` (the
`nvidia.cublas` namespace package resolves via PEP 420, no `__init__.py`
needed).

## D4 — Tag topology: `service:ai:models` registry tag

Substrate matches a module tag when it is a *prefix* of a host tag, and
hierarchical tags imply their parents. Consequences:

- Putting `service:ai:llm` on blackflame would start the llama.cpp service
  (built for `CMAKE_CUDA_ARCHITECTURES=121`, Spark/Blackwell — the 4070 is
  sm_89) and LM Studio. Not acceptable.
- Reusing `service:ai:llm:models` has the same trap: it is a child of
  `service:ai:llm`, so it would activate the same modules.

Instead the registry option module (`modules/ai/llm/default.nix`) is retagged
`service:ai:llm` → `service:ai:models`, and the definitions gain implications
`service:ai:llm ⇒ service:ai:models` and `service:ai:fermion ⇒
service:ai:models`. Every host that had the option before (wintersteel, via
`service:ai:llm`) still has it; blackflame gets it via `service:ai:fermion`;
unsouled/minimal still lack it. No module is tagged bare `service` or
`service:ai`, so the new tags' parent prefixes activate nothing.

## D5 — Service shape: mirror ninfer, one resident model

Dedicated system user in the `video` group, localhost default bind, port 9294
(after llama-cpp 9292 and ninfer 9293). `fermion serve` loads one resident
model, so the module throws a clear evaluation error unless exactly one
fermion-backend model is configured. The model's `settings.fermion` renders
1:1 onto serve flags; blackflame sets `ctx = "32k"` (the 8 GB VRAM ceiling with
the 4-bit Fermion-KV cache) and `kv = "auto"`. `HF_HUB_OFFLINE=1` keeps the
runtime off the network entirely.

## D6 — Licensing

The wheel is `Apache-2.0 AND LicenseRef-Fermion-Community-1.1`; the cuBLAS wheel
is NVIDIA proprietary. Both are marked unfree, so blackflame's nixpkgs config
gains `allowUnfree = true` (as wintersteel already has). The Fermion Community
License permits research, education and personal use; commercial use requires a
Fermion license — recorded here so the personal-use boundary is explicit.

## D7 — Verification

1. Per-host evaluation diff against the recorded baseline (blackflame gains the
   option, model and unit; wintersteel/unsouled/minimal identical).
2. `nix build` of the package (hash-pinned fetches) and of the blackflame
   toplevel.
3. Manual smoke (no sudo in the agent session): run the unit's exact command as
   the invoking user against the staged weights — `fermion doctor`, then serve,
   then an OpenAI chat completion via curl; `nvidia-smi` for VRAM and decode
   tok/s. Actual unit activation is left to the user's deploy (`panix deploy`).

## Measured on blackflame (2026-12-31, fermion-research 0.3.41)

- `fermion doctor` passes end to end: GPU detected (RTX 4070 Laptop, sm_89,
  CUDA 12.8), weights and draft head verified from the read-only store path,
  bundled tokenizer ready, speech extras correctly reported absent (the pruned
  dependencies do not break the runtime).
- Serve comes up as `Fermion-KV 4-bit (GPU) · 32K ctx` with 7.45 GB resident of
  8.19 GB; `--kv auto` picks the 4-bit Fermion-KV cache exactly as predicted
  (BF16's 8.9 GB does not fit). OpenAI completions are correct — "42" in
  301 ms at effort none — and responses are valid JSON (thinking content
  escapes its newlines). Sustained generation: 45–48 tok/s at effort medium
  (209 tokens in 4.6 s), GPU at 98% during decode.
- The speculative draft head ships and verifies, but the NVIDIA engine does not
  activate it on this 8 GB card: `spec_enabled` stays false even with an
  explicit `--spec` override and at both 32K and 16K context — the engine
  "switches the draft head off by itself when it does not pay". The measured
  45–48 tok/s is therefore the no-draft speed; the draft file stays in the
  model in case a future runtime enables it here.
