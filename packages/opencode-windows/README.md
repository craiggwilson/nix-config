# OpenCode on Windows: agentgateway + Keycloak

Adds only the agentgateway + Keycloak wiring to OpenCode. It does not
replace your config: `install.ps1` merges just the `agentgateway`
provider and the two plugins into whatever `opencode.json` already
exists, leaving every other setting untouched. Re-running it is safe —
our entries are replaced, never duplicated.

## Install

Prerequisite: OpenCode v2 (≥ 2.0.25, the version the Keycloak plugin is
verified against) on PATH.

```powershell
# unzip this bundle, then:
.\install.ps1
```

That writes to `%USERPROFILE%\.config\opencode` (or
`$env:XDG_CONFIG_HOME\opencode`), then prompts you to sign in with
Keycloak (`opencode auth login wilsonfamilyhq`). Models only appear
after login: the discovery plugin fetches them from the gateway with
the Keycloak token.

## What it does

- `opencode-keycloak-auth` (pinned, same version as `lib/pins.nix`) logs
  in to Keycloak as the public `opencode` client (PKCE, callback on
  `127.0.0.1:52818`, `offline_access` so the login survives days, not
  just the SSO session) and binds the resulting integration as
  `wilsonfamilyhq`.
- The `agentgateway` provider points at `https://agents.wilsonfamilyhq.com/v1`.
  The discovery plugin splits the gateway's model list into one provider
  per API format (Copilot, OpenCode Go ×4 formats, Wintersteel, and the
  `agentgateway-virtual/*` tiers). If you have no default model yet, the
  installer sets `agentgateway-virtual/balanced`; an existing default is
  kept.

## Keycloak

No realm change needed: the `opencode` client already allows the
`http://127.0.0.1:52818/callback` redirect URI used on Linux (same
`callbackPort`). If the client ever loses that URI, re-add it — logins
fail before any model appears.

## Regenerating

This bundle is built by `packages/opencode-windows.nix` from the shared
sources (`lib/agentgateway.nix`, `lib/opencode-keycloak.nix`,
`modules/programs/opencode/agentgateway-discovery/`). To rebuild it:

```bash
nix run .#opencode-windows
```

Do not hand-edit the generated `install.ps1` in the zip; edit the
sources and rebuild.
