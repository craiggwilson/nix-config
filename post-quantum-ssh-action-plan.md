# Post-Quantum SSH Action Plan

Investigated 2026-12-03 against the working copy (main @ 720a5e8a). Fleet: unsouled (this machine), blackflame, wintersteel, minimal.

## TL;DR

**You are already post-quantum on SSH key exchange everywhere you control. No SSH key rotation is needed.** OpenSSH 10.6p1 defaults to the `mlkem768x25519-sha256` hybrid KEX, nothing in nix-config or nix-private pins algorithm lists, and GitHub (which enabled ML-KEM on Oct 14 2026) was verified live to negotiate it with this machine today.

What remains: verify each host's sshd, add two one-line guardrail pins so PQ can never silently regress, bump the lock for OpenSSH 10.6p2, decide how to treat the Synology NAS, and defer ML-DSA keys until the ecosystem catches up (~2027).

## What post-quantum SSH means (and what it doesn't)

- **Key exchange (the urgent part):** `mlkem768x25519-sha256` — ML-KEM-768 (NIST FIPS 203, RFC 10042) combined with X25519. Hybrid, so it's no weaker than the classical half even if ML-KEM falls to cryptanalysis. This defeats *harvest-now-decrypt-later* — the only quantum threat that matters against recorded traffic today. OpenSSH default since 10.0 (Apr 2025).
- **Signatures (optional, new):** `ssh-mldsa44-ed25519` — ML-DSA-44 + Ed25519 composite for host/user key *authentication*. Stable under the IANA name since 10.6 (Oct 2026); the experimental `@openssh.com` name from 10.4/10.5 was **removed**, and any experimental keys must be regenerated. Protects only against an *active* quantum man-in-the-middle forging authentication — not a recorded-traffic threat.
- Clients ≥ 10.1 warn on non-PQ key exchange via `WarnWeakCrypto` (10.6 adds the matching sshd option).

## Verified current state (evidence)

| Area | State | Evidence |
| --- | --- | --- |
| Client, all users/hosts | OpenSSH 10.6p1, PQ-first KEX by default | `ssh -V` on unsouled; `ssh -Q kex` lists `mlkem768x25519-sha256`, `mlkem768nistp256-sha256`, `sntrup761x25519-sha512`; `ssh -Q sig` lists `ssh-mldsa44-ed25519` |
| Algorithm pins | **None anywhere** | grep for `kex`/`KexAlgorithms` across nix-config and nix-private → no hits; `~/.ssh/config` has no algorithm directives except work `CASignatureAlgorithms` |
| sshd (minimal, blackflame, unsouled, wintersteel) | Enabled via `core:ssh` tag; settings only set X11Forwarding/Password/Kbd → sshd defaults (mlkem first, classical fallbacks retained) | `modules/services/openssh/default.nix`; wintersteel gets sshd via the `craig@server` user tags; `nix eval .#nixosConfigurations.unsouled.config.services.openssh.package.version` → `10.6p1` (single nixpkgs input for all hosts) |
| GitHub | PQ KEX **verified live 2026-12-03** | `ssh -v git@github.com` → `kex: algorithm: mlkem768x25519-sha256`, authenticated "publickey". GitHub also dropped DH-group-exchange and SHA-1 RSA and raised the RSA floor to 3072 bits (Oct 14 2026) |
| User key | RSA-4096 (`SHA256:5gC9…qzQ`), no rotation needed | 1Password → secretspec → `~/.ssh/id_rsa`; pub written by HM (`modules/users/default.nix`); authorized on all hosts + minimal root (`modules/users/craig/default.nix`); used for git and jj signing. 4096 ≥ GitHub's new 3072 floor |
| Deploy key | `deploy_ed25519` | `modules/security/deploy-user/default.nix` |
| Known hosts | GitHub + work `@cert-authority` CAs via `UserKnownHostsFile`; LAN hosts pinned in `~/.ssh/known_hosts` | `modules/programs/git/default.nix`, `nix-private/substrate-modules/ssh/mongodb.nix` |
| Non-NixOS peers | Synology (DSM OpenSSH version **unknown** — check below); work 10gen bastions (work-controlled); possible macOS client (system ssh 10.5: PQ KEX yes, ML-DSA no) | `modules/locations/raeford/ssh/default.nix`, `~/.ssh/config` |
| Lock | nixpkgs has openssh 10.6p1; upstream 10.6p2 (2026-11-05) fixes `ssh-mldsa44-ed25519` as an allowed CA signature algorithm + a ChannelTimeout CPU spin | `nix eval` vs. release notes |

## Action plan

### Phase 1 — Verify (no changes, ~5 min)

```bash
sudo sshd -T | grep -i '^kexalgorithms '    # each host: expect mlkem768x25519-sha256 first
ssh -v synology true 2>&1 | grep -Ei 'kex:|warn'   # what the NAS negotiates; expect the PQ warning if DSM is old
```

Already done as part of this investigation: GitHub negotiated PQ (above), client capability confirmed, no pins found.

### Phase 2 — Guardrails (two one-line diffs in existing modules)

Defaults are already PQ-first, so these are redundancy — they make it impossible for a future hardening pin or module merge to silently drop PQ. The `^` prefix **prepends to the defaults instead of replacing them**, so every legacy peer (Synology, Windows, macOS 10.5) keeps connecting.

`modules/security/ssh/default.nix` — client, applies to every user on every host via `core:ssh`:

```nix
"*" = {
  # … existing settings …
  # Prepend the PQ hybrid KEX; '^' keeps all default fallbacks (sntrup, x25519, ECDH)
  KexAlgorithms = "^mlkem768x25519-sha256";
};
```

`modules/services/openssh/default.nix` — sshd on all hosts:

```nix
settings = {
  # … existing settings …
  # PQ-first with default fallbacks retained for legacy clients
  KexAlgorithms = [ "^mlkem768x25519-sha256" ];
};
```

### Phase 3 — Housekeeping

- **Bump the lock** (`nix-update` alias) to pick up openssh 10.6p2 — the CA-signature fix only matters for the future ML-DSA phase, but the ChannelTimeout fix and patch level are free.
- **Synology** (after the Phase 1 check): if DSM's sshd offers no PQ KEX, either accept-and-silence or upgrade DSM. Silencing uses the same Match-as-attr-name pattern the deploy-user module already uses, placed in `modules/locations/raeford/ssh/default.nix` next to the synology host entry:

  ```nix
  # NAS can't do PQ KEX; documented LAN-only risk exception
  "Match host synology*.raeford.wilsonfamilyhq.com".WarnWeakCrypto = "no-pq-kex";
  ```

- **Work bastions:** no action. Work-controlled; your client uses PQ if/when they offer it and falls back otherwise (with the ≥ 10.1 warning until then). Leave `CASignatureAlgorithms` alone — their host-cert CA is classical RSA/ed25519.

### Phase 4 — ML-DSA keys: DEFER (recommended), revisit ~2027

Why defer (ecosystem as of Dec 2026): GitHub accepts ML-KEM *key exchange* but not ML-DSA *user keys*; no support yet in 1Password, Tailscale SSH, Tabby, JSch/russh; macOS 10.5 and Win32-OpenSSH 10.4-preview only knew the removed experimental name; Debian 13 / Ubuntu 26.04 stable ship OpenSSH too old. The security gain only matters against an active quantum adversary — the recorded-traffic threat is already covered by Phase 2's KEX.

Checklist for when it lands:

1. `ssh-keygen -t mldsa44-ed25519 -f ~/.ssh/id_mldsa44_ed25519` (OpenSSH ≥ 10.6; regenerate any 10.4/10.5 experimental keys — the old name no longer loads).
2. Store in 1Password; add a secretspec entry writing `~/.ssh/id_mldsa44_ed25519` (pattern: `personalSshKey` in `modules/users/craig/default.nix`).
3. Add to `hdwlinux.user.publicKey` consumers: authorized_keys on all hosts, minimal's root, GitHub account — keeping the RSA key alongside for transition.
4. Update git + jj signing keys (`modules/programs/git`, `modules/programs/jujutsu`) once GitHub can verify ML-DSA signatures.
5. Servers: add an ML-DSA host key to `services.openssh.hostKeys` on all hosts (keep ed25519 for legacy clients).
6. Client: `HostKeyAlgorithms ^ssh-mldsa44-ed25519` and `PubkeyAcceptedAlgorithms ^ssh-mldsa44-ed25519` in the `*` block.
7. Optionally a second PQ deploy key for the deploy user.

### Out of scope (documented deliberately)

- **Tailscale/WireGuard transport is not PQ.** SSH straight to sshd over the tailnet still negotiates PQ KEX end-to-end; tailscaled-terminated "Tailscale SSH" lags OpenSSH (no ML-DSA host keys yet — tailscale/tailscale#22807).
- **secretspec/age keys are X25519** — a separate migration topic.
- **Work SSH CA** — classical and work-controlled.
- **Synology SSH** is only as good as DSM's bundled OpenSSH.

## Sources

- OpenSSH post-quantum page: <https://www.openssh.org/pq.html>
- OpenSSH release notes (10.6p2, 2026-11-05): <https://www.openssh.org/releasenotes.html>
- GitHub changelog — security improvements for SSH (ML-KEM enabled Oct 14 2026, RSA ≥ 3072, DH-GEx and SHA-1 RSA removed): <https://blog.github.com/changelog/2026-09-22-security-improvements-for-ssh/>
- RFC 10042 — `mlkem768x25519-sha256` for SSH: <https://www.rfc-editor.org/info/rfc10042>
