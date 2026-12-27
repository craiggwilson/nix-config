# Proposal: add-fermion-neutrino2

## Why

Fermion Research released Neutrino-2 (2026-12-23): a 26.4B looped reasoning model
compressed to 4.80 GB (1.45 bits/param) from Thinking Machines Lab's Inkling-2-Mini.
It keeps 98.8% of the base model's average across nine benchmarks, and its runtime
fits a full-speed 32K-context serving configuration in an 8 GB GPU — which is
exactly blackflame's RTX 4070 Laptop. It gives Craig a capable private reasoning
and tool-calling model on his personal laptop, independent of wintersteel.

## What changes

- A new substrate package (`packages/fermion.nix`) that packages the pinned
  `fermion-research` cp314 wheel with only the LLM serve path's runtime imports,
  plus the cuBLAS wheel Fermion's engine dlopens.
- A new service module (`modules/services/fermion/default.nix`) running
  `fermion serve` as a dedicated system user with the weights pre-staged read-only
  in the Nix store (`FERMION_MODEL_DIR` + `HF_HUB_OFFLINE=1`; the runtime never
  downloads). OpenAI-compatible API on 127.0.0.1:9294, mirroring the ninfer/llama-cpp
  service pattern.
- The Neutrino-2 model registered in `hdwlinux.ai.llm.models`
  (`modules/ai/llm/blackflame.nix`): server weights + speculative draft head,
  sha256-pinned as fermion's own runtime pins them.
- The model option's `type`/`backends` enums extended with `fermion`, and the
  option module retagged from `service:ai:llm` to a new `service:ai:models` tag
  that `service:ai:llm` and `service:ai:fermion` each imply. This keeps the
  registry option available wherever an AI LLM stack is selected without putting
  `service:ai:llm` on blackflame (which would also start the llama.cpp service —
  compiled for Spark's sm_121 — and LM Studio there).
- `blackflame` gains `service:ai:fermion` and `allowUnfree` (the Fermion
  Community License 1.1 and NVIDIA cuBLAS are not OSI-free).

## Out of scope

- OpenCode/agentgateway client routing: which alias (if any) points at the local
  model is a policy decision for a follow-up; the service is reachable via its
  OpenAI API today.
- The `collider` agent CLI and Phonon speech engines (their torch/transformers
  extras are not packaged).
- LAN exposure (fermion requires `--api-key` for non-loopback binds; secretspec
  wiring would be a follow-up).
- unsouled (4 GB VRAM runs the model only in degraded expert-offload mode, it is a
  managed endpoint, and work use needs a Fermion commercial license) and
  wintersteel (explicitly excluded).

## Impact

- `blackflame` gains one systemd unit, one model, and ~5.3 GB of store artifacts
  (wheel, cuBLAS, weights, draft head).
- `wintersteel`, `unsouled`, `minimal` configurations are unchanged; the tag
  implications preserve the registry option's availability on wintersteel exactly
  as before. Verified by per-host evaluation diffs.