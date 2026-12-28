# HDW Linux (nix-config)

Personal NixOS and Home Manager configuration using the [substrate](../substrate)
framework for modular, tag-based configuration management.

## Overview

This repository contains declarative system configurations for multiple hosts
and users, organized using a tag-based module system. Modules are automatically
included based on tags assigned to hosts and users, enabling flexible
composition of features across different machines.

## Prerequisites

- [Nix](https://nixos.org/download.html) with flakes enabled
- [Jujutsu (jj)](https://github.com/martinvonz/jj) for version control
- Access to sibling repositories:
  - `../substrate` - Core framework (required)
  - `../nix-private` - Private configuration and secrets (required)

### Enabling Flakes

Add to `~/.config/nix/nix.conf` or `/etc/nix/nix.conf`:

```
experimental-features = nix-command flakes
```

## Repository Structure

```
nix-config/
├── flake.nix           # Entry point - imports substrate and modules
├── flake.lock          # Locked dependencies
├── lib/                # Shared utilities
│   ├── colors.nix      # Theme color definitions
│   ├── pins.nix        # Single source of truth for every non-flake pin
│   └── types.nix       # Shared option types
├── modules/            # NixOS/Home Manager modules
│   ├── ai/             # AI tools and agents
│   ├── audio/          # Audio configuration
│   ├── desktop/        # Desktop environments
│   ├── gaming/         # Gaming setup
│   ├── hardware/       # Hardware-specific config
│   ├── hosts/          # Host definitions
│   ├── networking/     # Network configuration
│   ├── programs/       # Application configurations
│   ├── security/       # Security tools
│   ├── theming/        # Visual theming
│   ├── users/          # User definitions
│   └── ...             # Other categories
├── packages/           # Custom package definitions
└── shells/             # Development shell definitions
```

## Quick Start

### Building a Configuration

```bash
# Build a specific host configuration
nix build .#nixosConfigurations.blackflame.config.system.build.toplevel

# Build and switch to new configuration
sudo nixos-rebuild switch --flake .#blackflame
```

### Development Shells

```bash
# Enter the hdwlinux development shell
nix develop .#hdwlinux

# Available shells
nix develop .#go          # Go development
nix develop .#rust        # Rust development
nix develop .#typescript  # TypeScript development
nix develop .#mms         # MongoDB MMS development
```

### Updating Dependencies

```bash
# Update all flake inputs
nix flake update

# Update a specific input
nix flake lock --update-input nixpkgs
```

Flake inputs are only half the story — see [Pinned Dependencies](#pinned-dependencies)
for everything pinned outside the lockfile.

## Pinned Dependencies

Pins live in exactly two places, so an update never means grepping the whole tree:

| What | Where | Updated by |
|:-----|:------|:-----------|
| Flake inputs (nixpkgs, home-manager, disko, vicinae, …) | `flake.nix` / `flake.lock` | `nix flake update` |
| Every other source pin — package sources, VS Code extensions, Obsidian plugins, herdr mods, DMS plugins | `lib/pins.nix` | Edit the entry, then rebuild |

`lib/pins.nix` is a flat, commented registry: each entry is plain data (owner /
repo / rev or url, the integrity `hash`, and a `version` when the derivation uses
one). Package and module files `import` it and pull their fetch arguments from
there, so a dependency's rev and hash are edited in one spot.

Build-input hashes *coupled* to a source — `vendorHash`, `cargoHash`, `pnpmDeps`,
and fixed-output `outputHash` values — stay next to their builder in
`packages/*.nix`. They change in the same commit as the source pin they belong to,
and a wrong value fails the build rather than drifting silently.

To update a pinned dependency: find its entry in `lib/pins.nix`, bump the rev/tag
and hash (and version), update any coupled build hash in the matching
`packages/*.nix` file, then `nix build` the package to confirm.

One deliberate exception: AI model weights are content-addressed artifacts, not
software dependencies. Their HuggingFace `repo`/`name`/`sha256` entries live with
the service that serves them — `modules/ai/llm/wintersteel.nix` in this repo and
the image models in `../nix-private` — because they are host configuration that
changes when you change which models a host serves, not when you bump a tool.

## Hosts

| Host | Description | User Profile |
|:-----|:------------|:-------------|
| `blackflame` | System76 Serval WS laptop | craig@personal |
| `unsouled` | Dell XPS 15 9520 laptop | craig@work |
| `wintersteel` | Dell Pro Max with NVIDIA GB10 | craig@server |
| `minimal` | Minimal configuration for testing | - |

## Tag System

Tags control which modules are enabled. Tags are hierarchical and support
implications:

```nix
# Simple tag
"programming"

# Hierarchical tag
"desktop:compositors:niri"

# Tag with implications
{ "desktop" = [ "fonts" "graphics" ]; }
```

### Common Tags

| Tag | Description |
|:----|:------------|
| `desktop` | Graphical desktop environment |
| `programming` | Development tools |
| `desktop:compositors:mango` | MangoWM compositor |
| `desktop:compositors:niri` | Niri compositor |
| `desktop:shells:noctalia` | Noctalia desktop shell |
| `gaming` | Gaming support |
| `ai:agent` | AI coding assistants |
| `security:secrets` | Secret management |

## Module Structure

Modules use the substrate pattern:

```nix
{
  config.substrate.modules.category.name = {
    tags = [ "required-tag" ];

    nixos = { lib, pkgs, ... }: {
      # NixOS-specific configuration
    };

    homeManager = { config, lib, pkgs, ... }: {
      # Home Manager configuration
    };

    generic = {
      # Shared configuration (applied to both)
    };
  };
}
```

## External Dependencies

### Substrate

The [substrate](../substrate) framework provides:

- Module tree type system
- Tag-based module filtering
- Host and user configuration types
- NixOS and Home Manager builders
- flake-parts integration

See `../substrate/README.md` for framework documentation.

### nix-private

Private configuration containing:

- Secrets and credentials
- Host-specific private data
- Work-related configurations

## Version Control

This repository uses **Jujutsu (jj)**, not Git:

```bash
jj status          # Show working copy status
jj diff            # Show changes
jj commit -m "msg" # Create a commit
jj new             # Start a new change
jj squash          # Squash changes into parent
jj log             # View commit history
```

## Testing

### Validate Configuration

```bash
# Check flake outputs
nix flake check

# Build without switching (dry run)
nix build .#nixosConfigurations.blackflame.config.system.build.toplevel

# Show what would change
sudo nixos-rebuild dry-activate --flake .#blackflame
```

### GB10 / Dell Pro Max

The `wintersteel` host targets the ARM64 Grace Blackwell platform and imports the
community [`nixos-dgx-spark`](https://github.com/graham33/nixos-dgx-spark)
module. It uses NVIDIA's kernel by default; this is currently the practical
choice for GB10 Ethernet and GPU support.

Before installing, boot the factory DGX OS once and apply available firmware
updates. Factory firmware may not boot NixOS until it has been updated. Then
boot a NixOS ARM64 installer and generate the machine-specific hardware
configuration for reference. The Disko layout is in
`modules/hosts/wintersteel/_disko.nix`; it targets the Kioxia drive by
`/dev/disk/by-id/nvme-EG6_KIOXIA_2048GB_2GLCT1TNZ464`. Verify that path from the
live installer before applying it because Disko will erase the selected disk.

```bash
sudo nixos-generate-config --root /mnt --dir /tmp/wintersteel-hardware
```

The upstream project also provides a USB image if a ready-made installer is
more convenient:

```bash
nix build github:graham33/nixos-dgx-spark#usb-image
```

The layout uses an unencrypted Btrfs filesystem with separate `root`, `nix`,
and `home` subvolumes. It does not create swap initially: swapping model data
to the SSD would be a severe latency cliff for an AI-serving box. Add a
dedicated swap device later if operational testing shows that is preferable.

This initial host is intentionally headless: `craig@server` is limited to base
tools, Herdr Core (enabled for any `user:craig` account), and the llama.cpp
service; desktop, theming, and programming profiles are not enabled.
Root SSH login is disabled. Services such as llama.cpp and Herdr Core
run without requiring Craig to be logged in.

The host also runs Herdr Core as a lingering user service. From a Herdr client
with SSH access over Tailscale, add it as a machine with
`hc machine add craig@wintersteel --name wintersteel`; agents and their
processes can then run on the GB10 and remain available after logout. Agent
installations and model/provider routing are configured separately.

Once the disk layout is known, validate and build the host with:

```bash
nix eval .#nixosConfigurations.wintersteel.config.system.build.toplevel.drvPath
nix build .#nixosConfigurations.wintersteel.config.system.build.toplevel
```

Do not enable the optional 64K-page kernel or GPU clock cap until the stock
4K configuration is booting and its thermals are understood.

### Test Substrate

```bash
# Run substrate tests
nix flake check ../substrate
```

## Troubleshooting

### Common Issues

**Flake lock out of date:**
```bash
nix flake update
```

**Substrate not found:**
Ensure `../substrate` exists and contains a valid flake.

**Private config not found:**
Ensure `../nix-private` exists and contains a valid flake.

**Tag validation errors:**
Check that all tags used in modules are defined in `flake.nix` under
`substrate.settings.tags`.

## License

Personal configuration - not intended for general use.
