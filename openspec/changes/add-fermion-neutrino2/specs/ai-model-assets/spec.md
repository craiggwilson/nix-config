## MODIFIED Requirements

### Requirement: Local LLM assets are declared as GGUF models

The local LLM option SHALL accept named models of the supported types (`gguf`,
`ninfer`, `fermion`) with categories, priority, settings, and files. Each file
SHALL identify its name, repository, and content hash; its URL SHALL derive from
those fields and the optional subdirectory. Generated model paths SHALL be
read-only. The option SHALL be available on every host that selects an AI LLM
service stack (`service:ai:llm` or `service:ai:fermion`, via the implied
`service:ai:models` tag).

#### Scenario: Declare a model file

- **WHEN** a model uses a supported type and declares a file with repository and hash metadata
- **THEN** the file URL and read-only model path are derived from the declaration

#### Scenario: Unsupported local model type

- **WHEN** a local LLM model uses a type outside the supported set
- **THEN** module evaluation rejects the model

#### Scenario: Registry availability follows the service stack

- **WHEN** a host selects `service:ai:llm` or `service:ai:fermion`
- **THEN** the local LLM option is defined for that host
- **AND** a host selecting neither SHALL NOT define the option

## ADDED Requirements

### Requirement: The fermion serve service is host-gated and offline

The fermion service module SHALL be selected by `service:ai:fermion` and SHALL
run `fermion serve` as a dedicated system user with the declared model files
staged read-only in the Nix store via `FERMION_MODEL_DIR` and
`HF_HUB_OFFLINE=1`, so the runtime SHALL NOT download weights at serve time.
The module SHALL fail evaluation unless exactly one fermion-backend model is
configured.

#### Scenario: blackflame serves Neutrino-2

- **WHEN** the `blackflame` configuration, which declares `service:ai:fermion`, is evaluated
- **THEN** a `fermion` systemd unit SHALL be configured bound to localhost
- **AND** the unit's environment SHALL point `FERMION_MODEL_DIR` at a read-only store path containing the declared weight files
- **AND** `HF_HUB_OFFLINE` SHALL be set

#### Scenario: Other hosts are unaffected

- **WHEN** the `wintersteel`, `unsouled`, or `minimal` configurations are evaluated
- **THEN** no `fermion` unit, user, or firewall rule SHALL be configured

#### Scenario: Model count is enforced

- **WHEN** zero or more than one fermion-backend model is configured on a host that selects `service:ai:fermion`
- **THEN** evaluation SHALL fail with a message naming the problem