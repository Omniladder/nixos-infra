# Current Problem: Bringing the Laptop Under This Repo

Status as of 2026-12-13. Written for review, so it describes the problem and the open decisions, not the solution.

## Context

The laptop (`Dustin-Vivobook-Nix`, ASUS Vivobook) already runs NixOS. This repo is meant to become its single source of truth. It is the first machine in the fleet, so whatever we set up here becomes the pattern for the others.

The repo is in an early state:

- No commits exist yet. Everything is staged in the index but not committed.
- The flake lives in `src/`, while the root docs (`README.md`, `CLAUDE.md`, `TODO.md`) describe the layout at the root.
- One host is defined in `src/flake-parts/machines.nix`, with one role (`roles/laptop-station.nix`) and one user module (`modules/omniladder.nix`).
- `nix flake check` has not been run. The `formatting` check is a stub that always passes.

## The Problem

We need to move the laptop from hand-managed NixOS to config that lives in this repo, without breaking the machine. Several things are unresolved:

### 1. Hardware is described in a way that doesn't match our principles

`src/hosts/asus-vivobook-hardware.nix` is raw `nixos-generate-config` output. It mounts `/` and `/boot` by UUID. `CLAUDE.md` (principle 6) requires disks by `/dev/disk/by-id/`, so this needs to change.

The laptop's system disk is:

```
/dev/disk/by-id/nvme-WD_PC_SN560_SDDPNQE-1T00-1102_23301V803946
```

with partitions `-part1` (`nvme0n1p1`) and `-part2` (`nvme0n1p2`).

Blocked: we don't yet know which partition holds `/` and which holds `/boot`. Changing the mounts without that mapping risks an unbootable laptop. Needed: `lsblk -o NAME,FSTYPE,UUID,MOUNTPOINTS /dev/nvme0n1`.

### 2. Two competing patterns for hardware facts

- **`CLAUDE.md`** describes `my.hardware` options: hosts declare facts, shared modules turn them into config, and features are toggled with `my.<feature>.enable`.
- **The code** uses plain NixOS imports with no custom options.

The choice affects how every later host is written. Options:

- **A.** Adopt the `my.hardware` pattern now. More structure, reusable across hosts, one extra layer to debug.
- **B.** Use plain config for now and revisit when the homelab needs shared facts. Simpler, but hosts get edited directly.

Recommendation: B. Update `CLAUDE.md` so the docs match whichever is chosen.

### 3. The docs and the code disagree on layout

`CLAUDE.md` describes `modules/roles|features|hosts/` with import-tree auto-discovery. Import-tree is not in the flake, and the directories are at `src/roles`, `src/hosts`, and `src/modules`. `TODO.md` also lists `keys.nix`, which was replaced by `secrets/secrets.nix`.

### 4. Secrets can't decrypt on the laptop yet

`secrets/secrets.nix` lists only the agenix key for `omniladder-password.age`. The laptop's SSH host key is not in the list, so the password secret cannot be decrypted at activation. The host key has to be added and the secret rekeyed before activation can succeed.

### 5. Unverified build

We have not run `nix flake check` or `nix build` for the laptop's configuration. Until we do, we don't know whether the current config even evaluates.

### 6. Work not started

Home-manager is declared as an input but not used. The zsh, nvim, tmux, git, and niri config from the old CatP repo (in `hidden/`) has not been ported.

## Decisions Needed

1. Hardware pattern: A (`my.hardware`) or B (plain config)? Recommendation: B.
2. Layout: update `CLAUDE.md` to match the `src/` layout, or move the code to match `CLAUDE.md`?
3. Which partition is `/` and which is `/boot`? Needs the `lsblk` output.

## Resolved

- Source of truth: GitHub now, Forgejo in Phase 3 (see `TODO.md` decision log).

## Next Steps (once decisions are made)

1. Confirm partition mapping and switch mounts to `/dev/disk/by-id/...`.
2. Add the laptop's host key to `secrets/secrets.nix` and rekey the secret.
3. Make `nix flake check` and the laptop build pass.
4. Commit the baseline.
5. Port home-manager and niri from `hidden/`.

## References

- `CLAUDE.md`: principles and patterns
- `ARCHITECTURE.md`: design
- `TODO.md`: roadmap and open questions
- `src/hosts/asus-vivobook-hardware.nix`: current hardware config
