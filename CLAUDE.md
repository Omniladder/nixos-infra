# Guide for Claude Code Sessions

This document provides guidance for Claude Code (or other AI assistants) working on this centralized NixOS infrastructure project. It captures patterns, conventions, gotchas, and workflows specific to this repository.

## Table of Contents

- [Project Context](#project-context)
- [Core Principles](#core-principles)
- [Repository Patterns](#repository-patterns)
- [Common Tasks](#common-tasks)
- [What NOT to Do](#what-not-to-do)
- [Troubleshooting Patterns](#troubleshooting-patterns)
- [Testing Approach](#testing-approach)
- [Deployment Safety](#deployment-safety)

## Project Context

This repository manages a personal computing fleet using NixOS:
- **Laptop** (workstation, niri desktop, development)
- **Desktop** (workstation, gaming, Windows VM)
- **Homelab** (server, Forgejo, CI, services)
- **Router** (network gateway, NAT, firewall, VLANs; planned as a VM on the homelab until it has its own computer, so keep machine-specific facts out of its role)
- **Edge** (AWS EC2, exit node, monitoring)
- **Installer** (USB/netboot rescue)

**Key characteristic**: This is production infrastructure for one person's daily computing, not a toy project. Changes must be conservative, tested, and reversible.

**Maintenance goal**: 1-2 hours per month once stable. Every addition must justify the complexity it adds.

## Core Principles

These seven principles override all other considerations. When in doubt, refer back to these:

### 1. Everything is Declared

**Rule**: No manual changes on machines. All config lives in this repository.

**Implications for you**:
- Never suggest SSH-ing into a machine to run manual commands (except for observation)
- Never suggest editing files directly on a host
- When a user reports a problem, your solution must be a change to this repository

**Example**:
```
BAD:  "SSH into the router and run 'systemctl restart dnsmasq'"
GOOD: "Add services.dnsmasq.enable = true; to modules/roles/router.nix, commit, and let CI deploy"
```

### 2. One Source of Truth

**Rule**: The repository is the only source of truth: every change, and every definition of a host's config and state, lives in it. Forgejo (or GitHub during initial build) is canonical. State data itself (databases, media, service files) stays in `/srv/state` and backups, not in git; the repo declares where it lives and how it is backed up (see principle 7).

**Implications for you**:
- Never suggest `nixos-rebuild switch` pointing at a local working directory in production
- All production changes go through git � CI � deploy
- The laptop is the only exception (can force-deploy in emergencies)

### 3. Smallest Platform That Works

**Rule**: About five flake inputs total. Use built-in NixOS modules. No custom solutions when existing tools work.

**Implications for you**:
- Before adding a flake input, check if the functionality exists in nixpkgs or a built-in module
- Prefer `services.caddy` over a custom reverse proxy implementation
- Prefer `networking.nat` over custom iptables scripts
- When proposing a new dependency, explicitly justify why existing tools don't work

**Current flake inputs** (track these, stay under ~5-7 total excluding core):
- nixpkgs (required)
- home-manager (required)
- flake-parts (required for organization)
- agenix (secrets)
- deploy-rs (deployments)
- disko, nixos-facter-modules, claude-code, nix-index-database (current set: see src/flake.nix)

### 4. Stable by Default

**Rule**: Critical systems run the NixOS stable channel. Monthly `flake.lock` updates. Release upgrades twice a year. Not every host has to be stable; workstations may track newer software where a feature needs it.

**Critical systems**: router, homelab, edge (anything that breaks networking, services or access if an update goes wrong).

**Implications for you**:
- Never suggest moving a critical host to the unstable channel
- Workstations may use unstable, but prefer a per-package overlay over a fleet-wide channel switch
- When a user wants bleeding-edge software on a critical host, decline it or create an overlay for that specific package

### 5. Breakage is Cheap

**Rule**: CI builds everything before deploy. Rollbacks are trivial. Make it safe to try changes.

**Implications for you**:
- Always ensure `nix flake check` passes before suggesting a commit
- Suggest testing in a VM first for risky changes: `nixos-rebuild build-vm --flake .#<host>`
- Remind users that rollback is always available via boot menu or `deploy-rs` magic rollback

### 6. Config Uses Names I Control

**Rule**: Interfaces named by MAC, disks by ID, never kernel names like `ens3` or `/dev/sda`.

**Implications for you**:
- When suggesting hardware config, always use `/dev/disk/by-id/...` for disks
- Use the `my.hardware` abstraction for NICs (MAC addresses, not interface names)
- Never write code that directly references `eth0`, `wlan0`, etc.

**Pattern**:
```nix
# Host declares facts
my.hardware = {
  disk = "/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_...";
  nics.lan = "aa:bb:cc:dd:ee:ff";
};

# Shared module converts to systemd names
systemd.network.links."10-lan" = {
  matchConfig.MACAddress = config.my.hardware.nics.lan;
  linkConfig.Name = "lan";
};
```

### 7. Config and State Are Separate

**Rule**: Config in git, state in `/srv/state` and backups. Rebuilding from scratch requires only git + backups.

**Implications for you**:
- Never put state in `/etc` or the Nix store
- Service state goes in `/srv/state/<service-name>`
- All live data (media, databases, logs) goes under `/srv/` on the homelab's main disk. The 2TB HDD (`/srv/backups`) holds only backups
- Make sure backups cover state, not config (config is already in git)

## Documentation Structure

This repository has comprehensive documentation:

- **Root Level**:
  - `ARCHITECTURE.md` - Deep technical design and principles
  - `README.md` - Project overview and quick start
  - `TODO.md` - Roadmap, open questions, current phase
  - `CLAUDE.md` - This file (AI assistant guidance)

- **docs/**:
  - `getting-started.md` - Initial setup and onboarding
  - `development.md` - Development workflows and practices
  - `provisioning.md` - Adding new machines
  - `deployment.md` - CI/CD pipeline and updates
  - `troubleshooting.md` - Debugging and recovery

- **docs/arch/** - Architecture Decision Records (ADRs):
  - Why we chose flake-parts + import-tree
  - Why roles and features pattern
  - Why hardware abstraction
  - Why agenix for secrets

- **docs/style/** - Implementation Patterns:
  - specialArgs usage conventions
  - Service option helpers (mkServiceOptionSet)
  - Nix wrapper modules (nvim, zsh)
  - keys.nix single source
  - Deployment progression (nixos-rebuild → deploy-rs)
  - Distributed builds setup
  - Homepage dashboard generation

**When helping**: Reference these docs liberally. Point users to the right guide for their question.

## Repository Patterns

### Flake-Parts Organization

Hosts are defined in `src/flake-parts/machines.nix`. The other outputs are flake-parts modules under `src/flake-parts/`, all loaded from the `imports` list in `src/flake.nix`:
- `devshell.nix` - Defines development environment
- `language-shells.nix` - One dev shell per `src/packaging/` folder (`nix develop .#py`), read from the bundle itself
- `formatter.nix` - Defines code formatter (nixfmt)
- `checks.nix` - Defines tests and lints

**When to edit**:
- Adding a new host? Edit `src/flake-parts/machines.nix`
- Adding a dev tool? Edit `src/flake-parts/devshell.nix`
- Adding a test? Edit `src/flake-parts/checks.nix`
- Adding a shared system setup (users, etc.)? Add a file to `src/modules/`
- Adding a bundle of tools for one kind of work (e.g. Python)? Add `src/packaging/<name>/default.nix`
- Adding a custom package? Add it under `packages/`

### Import-Tree Auto-Discovery (planned, not in use)

import-tree is not yet in the flake. `flake.nix` and roles import files explicitly. The rule below applies once import-tree is added.

Every `.nix` file under `modules/roles/`, `modules/features/`, `modules/hosts/` would be automatically imported. No manual import lists.

**Rules**:
- Every file must be a valid NixOS module (function returning attrset)
- To disable a module without deleting it, rename to `.nix.disabled`
- Adding a new feature? Just create `modules/features/newfeature.nix`, it's auto-discovered

### Roles and Features Pattern

**Every host has exactly one role** + **feature toggles**.

**Roles** (mutually exclusive):
- `workstation` - Interactive machines (laptop, desktop)
- `server` - Homelab and service hosts
- `router` - Network gateway
- `edge` - Cloud instances
- `installer` - Rescue environment

**Features** (opt-in):
- `gaming` - Steam, gamemode, etc.
- `dev` - Development toolchains
- `monitoring` - Prometheus exporters
- `headscale` - Tailscale coordination server
- etc.

**Pattern**:
```nix
# modules/hosts/desktop/default.nix
{
  my.role = "workstation";  # Exactly one

  # Zero or more features
  my.gaming.enable = true;
  my.dev.enable = true;
  my.dev.languages = [ "go" "rust" ];
}
```

**When to create a feature vs. put it in a role**:
- If ALL hosts of a role need it � put it in the role
- If SOME hosts of a role need it � make it a feature
- If it's specific to ONE host � put it in the host file

### Hardware Abstraction

Hardware facts are declared as data, converted to config by shared modules.

**Pattern**:
```nix
# In modules/hosts/<hostname>/default.nix
my.hardware = {
  disk = "/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_S64ANJ0TA123456";
  nics.lan = "aa:bb:cc:dd:ee:ff";
  nics.wan = "bb:cc:dd:ee:ff:00";  # Only for routers
};

# A shared module (modules/features/disko.nix) uses my.hardware.disk
# Another shared module (modules/features/network-renames.nix) uses my.hardware.nics
```

**Why**: Makes configs portable. Hardware can change without rewriting config.

**When adding a new host**:
1. Run `nixos-facter -o facter.json` on the target
2. Extract disk ID and NIC MACs
3. Add to `my.hardware` in the host config

### Secrets with Agenix

Secrets are encrypted with agenix, decrypted at activation time to `/run/agenix/<name>`.

**Adding a secret**:
```bash
agenix -e secret-name.age
# Edit in $EDITOR, save

# Add to secrets/secrets.nix
"secret-name.age".publicKeys = [ homelab laptop ];
```

**Using in config**:
```nix
age.secrets.secret-name = {
  file = ../../secrets/secret-name.age;
  owner = "service-user";
  mode = "0400";
};

services.example.passwordFile = config.age.secrets.secret-name.path;
```

**Important**: Never put plaintext secrets in the Nix store. Always use `*File` options.

## Common Tasks

### Adding a New Feature

1. Create `modules/features/<feature-name>.nix`:
```nix
{ config, lib, pkgs, ... }:
let
  cfg = config.my.<feature-name>;
in {
  options.my.<feature-name> = {
    enable = lib.mkEnableOption "<feature description>";
    # Additional options as needed
  };

  config = lib.mkIf cfg.enable {
    # Implementation
  };
}
```

2. Enable on a host in `modules/hosts/<hostname>/default.nix`:
```nix
my.<feature-name>.enable = true;
```

3. Test: `nix build .#nixosConfigurations.<hostname>.config.system.build.toplevel`

### Adding a New Host

1. Create `modules/hosts/<hostname>/default.nix`:
```nix
{ ... }: {
  my.role = "<role>";
  my.hardware = {
    disk = "/dev/disk/by-id/...";
    nics.lan = "aa:bb:cc:dd:ee:ff";
  };

  # Features
  # Host-specific config
}
```

2. Add to `flake-parts/machines.nix`

3. Generate host SSH key, add to `secrets/secrets.nix`

4. Test: `nix build .#nixosConfigurations.<hostname>.config.system.build.toplevel`

### Testing Changes

**Always test before deploying to production:**

1. **Build test**: `nix build .#nixosConfigurations.<host>.config.system.build.toplevel`
2. **Flake check**: `nix flake check` (runs all tests and checks)
3. **VM test** (for risky changes): `nixos-rebuild build-vm --flake .#<host>`
4. **Deploy to test host** (if available)
5. **Deploy to production** (via CI or `deploy-rs`)

**For router changes specifically**:
- ALWAYS test in a VM first
- Use the nixosTest in `src/flake-parts/checks.nix`
- Have physical access before deploying (in case it breaks)
- Use `--magic-rollback` and `--confirm-timeout` with deploy-rs

### Updating Dependencies

**Monthly flake.lock update**:
```bash
nix flake update
# Review the diff, then commit flake.lock and push when ready.
# CI will build and deploy if tests pass
```

**Upgrading NixOS release** (twice yearly):
```bash
# In flake.nix, update nixpkgs input
inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";

nix flake lock --update-input nixpkgs
# Test thoroughly, then commit
```

### Adding a Service to Homelab

**For built-in NixOS services**:
```nix
# In modules/hosts/homelab/default.nix
services.jellyfin.enable = true;
services.jellyfin.openFirewall = true;

# Add Caddy route
services.caddy.virtualHosts."jellyfin.example.com".extraConfig = ''
  reverse_proxy localhost:8096
'';
```

**For containerized services**:
```nix
containers.myapp = {
  autoStart = true;
  privateNetwork = true;
  hostAddress = "10.42.20.1";
  localAddress = "10.42.20.50";

  config = { pkgs, ... }: {
    services.myapp.enable = true;
  };

  bindMounts."/state" = {
    hostPath = "/srv/state/myapp";
    isReadOnly = false;
  };
};
```

### Checking Fleet Status

**Which commit each host runs**:
```bash
# On each host
cat /run/current-system/nixos-version
# Or check Grafana dashboard "Fleet Overview"
```

**Logs**:
```bash
# On the host
journalctl -u <service> -f

# Or query Loki via Grafana
{host="<hostname>"} |= "error"
```

**Metrics**: Check Grafana dashboards

## What NOT to Do

### Anti-Patterns

1. **Don't use unstable channel system-wide**
   - BAD: `inputs.nixpkgs.url = "nixpkgs/nixos-unstable"`
   - GOOD: Use stable, add unstable packages via overlay on laptop only

2. **Don't create features for one-off config**
   - BAD: `modules/features/desktop-specific-tweak.nix` used only on one host
   - GOOD: Put it directly in `modules/hosts/desktop/default.nix`

3. **Don't add flake inputs without justification**
   - BAD: Adding a flake input for a single package available in nixpkgs
   - GOOD: Use `pkgs.package-name` from nixpkgs

4. **Don't put secrets in the Nix store**
   - BAD: `services.foo.password = "hunter2";`
   - GOOD: `services.foo.passwordFile = config.age.secrets.foo-password.path;`

5. **Don't use kernel-assigned names**
   - BAD: `networking.interfaces.ens3.useDHCP = true;`
   - GOOD: Use `my.hardware.nics` and systemd renames

6. **Don't skip CI for production deploys**
   - BAD: `nixos-rebuild switch --flake .` on a production host
   - GOOD: Commit, push, let CI build and deploy
   - Exception: Laptop can force-deploy in emergencies with `--force` flag

7. **Don't add complexity without clear value**
   - Ask: "Does this make operations simpler, or just more clever?"
   - The goal is a stable fleet, not a showcase of every Nix feature

### Rabbit Holes to Avoid

These are explicitly out of scope (see TODO.md):
- Custom ISO builder (use nixos-generators when needed)
- Terranix (use plain HCL first)
- Custom monitoring dashboards (use Grafana community dashboards)
- Home Assistant automation (wait until smart home devices exist)
- Custom firewall DSL (use built-in nftables options)
- Fleet orchestration tool (deploy-rs is sufficient)
- Custom secrets tool (agenix works)

**If a user asks for these**, politely redirect to the scope rules in TODO.md and suggest simpler alternatives.

## Troubleshooting Patterns

### Host Won't Build

1. **Check syntax**: `nix flake check`
2. **Check specific host**: `nix build .#nixosConfigurations.<host>.config.system.build.toplevel`
3. **Read error carefully**: Nix errors are verbose but usually accurate
4. **Common issues**:
   - Missing `imports = [ ];` in a module
   - Typo in option name
   - Infinite recursion (check for circular dependencies)
   - Accessing option that doesn't exist (check `mkIf` conditions)

### Deploy Fails

1. **Check CI logs** (if deploying via CI)
2. **Verify SSH access**: `ssh deploy@<host>`
3. **Check signing**: Ensure host trusts the signing key
4. **Rollback**: If host is broken, reboot and select previous generation
5. **Force deploy from laptop** (emergency only):
   ```bash
   nix run .#deploy -- .#<host> --force
   ```

### Router Breaks Internet

**This is why we have safety mechanisms:**

1. **Wait 3 minutes**: Magic rollback will auto-revert
2. **Reboot the router**: Boot menu has previous generation
3. **Physical access**: Connect to dedicated management port (port 4)
4. **Tailscale SSH**: Router is on the tailnet, accessible even if LAN is broken
5. **Last resort**: Swap back to Verizon router temporarily

**Prevention**: Always test router configs in a VM first, always use `--magic-rollback`.

### Service Won't Start

1. **Check status**: `systemctl status <service>`
2. **Check logs**: `journalctl -u <service> -f`
3. **Check dependencies**: Does it need a secret, network, or another service?
4. **Check permissions**: Does the service user have access to state directories?
5. **Check firewall**: Is the port open?

### Secrets Won't Decrypt

1. **Check host key**: Is the host's SSH key in `secrets/secrets.nix` for this secret?
2. **Re-encrypt**: `agenix -r` to rekey all secrets
3. **Check file path**: Does `age.secrets.<name>.file` point to the correct `.age` file?
4. **Check permissions**: `mode`, `owner`, `group` in the age.secrets config

## Testing Approach

### Levels of Testing

1. **Build-time** (`nix flake check`):
   - Type checking
   - Module checks
   - nixosTests

2. **VM testing** (`nixos-rebuild build-vm`):
   - Boot the config in QEMU
   - Test services locally
   - Safe for risky changes

3. **CI testing** (GitHub Actions or Forgejo Actions):
   - Build all hosts
   - Run all checks
   - Generate SBOMs
   - Blocks deployment if failing

4. **Staging** (if available):
   - Deploy to a test host first
   - Verify manually

5. **Production with rollback**:
   - Deploy with `--magic-rollback` (for router)
   - Monitor metrics and logs
   - Confirm success or auto-revert

### Writing nixosTests

Tests go in `src/flake-parts/checks.nix`:

```nix
{
  checks.example-test = nixosTest {
    name = "example";
    nodes = {
      server = { ... }: {
        imports = [ ./modules/hosts/homelab ];
      };
      client = { ... }: {
        # Minimal config
      };
    };
    testScript = ''
      server.wait_for_unit("multi-user.target")
      client.wait_for_unit("network.target")
      client.succeed("ping -c1 server")
      client.succeed("curl http://server")
    '';
  };
}
```

**When to write a test**:
- Critical infrastructure (router, DNS, DHCP)
- Complex interactions (multi-service setups)
- Regression prevention (if something broke before)

**When NOT to write a test**:
- Simple configs that are obviously correct
- Services with upstream tests
- One-off host-specific tweaks

## Deployment Safety

### Update Flow

```
Developer � Git � Forgejo � CI � Build � Sign � Deploy � Verify
```

1. **Developer**: Edits locally, commits, pushes
2. **Git**: Forgejo receives push (GitHub is a mirror)
3. **CI**: Forgejo Actions builds all hosts
4. **Build**: Outputs are built, checked, and linted
5. **Sign**: Homelab signing key signs builds
6. **Deploy**:
   - Laptop: Pulls on boot/resume (comin)
   - Desktop: CI wakes with WoL, pushes (deploy-rs)
   - Edge: CI pushes (deploy-rs)
   - Router: Manual trigger with magic rollback
   - Homelab: Timer pulls and rebuilds
7. **Verify**: Metrics, logs, alerts confirm success

### Per-Host Safety

| Host | Safety Mechanism |
|------|------------------|
| Laptop | Rollback via boot menu, user is present |
| Desktop | Rollback via boot menu, WoL from CI |
| Homelab | Timer-based updates, rollback via boot menu |
| Router | Magic rollback (auto-revert in 3 min), hardware watchdog, Tailscale SSH |
| Edge | Rollback via boot menu, external monitoring |

### Break-Glass Procedures

**If Forgejo is down**:
- Laptop can deploy directly from local git clone
- Requires `--force` flag to bypass CI
- Laptop's SSH and signing keys are already trusted

**If laptop is lost**:
- Deploy keys can be revoked by committing to `keys.nix` from another machine
- Homelab will pull and remove laptop's key
- Re-encrypt secrets without laptop's key

**If everything is broken**:
- Installer USB boots a rescue environment
- Has deploy keys authorized
- Can rebuild any host from the repo

## Working with This Project

### Your Role as Claude Code

When working on this project, you should:

1. **Understand before suggesting**: Read the relevant module files before proposing changes
2. **Follow the principles**: These are constraints, not suggestions
3. **Be conservative**: This is production infrastructure, stability over cleverness
4. **Test thoroughly**: Suggest testing steps for every change
5. **Explain trade-offs**: When there are multiple approaches, explain pros/cons
6. **Stay in scope**: Don't suggest rabbit holes (see TODO.md)
7. **Respect the roadmap**: Check TODO.md to see what phase we're in

### Questions to Ask Yourself

Before suggesting a change:
- Does this follow the seven design principles?
- Is this the simplest solution that works?
- Does this require adding a new flake input? (If yes, strongly justify)
- Can this be tested safely before production deployment?
- Is this in scope for the current phase? (Check TODO.md)
- Does this add more maintenance burden than value?

### When in Doubt

1. **Check existing patterns**: Look at how similar things are done elsewhere in the repo
2. **Consult ARCHITECTURE.md**: The deep dive on design decisions
3. **Check TODO.md**: Current phase, open questions, rabbit holes to avoid
4. **Ask the user**: Better to clarify than to assume

### Communication Style

This project values:
- **Concise explanations**: Get to the point, this is infrastructure not prose
- **Explicit trade-offs**: "Option A is simpler but less flexible; Option B is more complex but handles edge case X"
- **Actionable next steps**: "Here's what to do next: 1. X, 2. Y, 3. Z"
- **Honest limitations**: "This approach won't handle X, you'd need Y for that"

Avoid:
- Unnecessary superlatives ("amazing", "perfect", "revolutionary")
- Vague praise ("this is great!")
- Suggesting features not asked for
- Over-engineering simple tasks

## Quick Reference: Where to Look

**User asks about...**
- Overall architecture → `ARCHITECTURE.md`
- Getting started → `docs/getting-started.md`
- Adding a feature → `docs/development.md#adding-a-new-feature`
- Provisioning a host → `docs/provisioning.md`
- Why we chose X → `docs/arch/` (ADRs)
- How to implement Y → `docs/style/` (patterns)
- Current phase/roadmap → `TODO.md`
- Troubleshooting Z → `docs/troubleshooting.md`

**Implementation patterns**:
- specialArgs usage → `docs/style/specialargs-usage.md`
- Service abstractions → `docs/style/service-option-helpers.md`
- Wrapper packages → `docs/style/nix-wrapper-modules.md`
- Public keys → `docs/style/keys-single-source.md`
- Deployment → `docs/style/deployment-progression.md`
- Distributed builds → `docs/style/distributed-builds.md`
- Homepage integration → `docs/style/homepage-dashboard.md`

**Architectural decisions**:
- flake-parts + import-tree → `docs/arch/001-flake-parts-import-tree.md`
- Roles and features → `docs/arch/002-roles-and-features.md`
- Hardware abstraction → `docs/arch/003-hardware-abstraction.md`
- Agenix secrets → `docs/arch/004-agenix-secrets.md`

## Conclusion

This infrastructure is built with care, designed for stability, and optimized for minimal ongoing maintenance. Every change should respect these goals.

**Remember**: The point is a stable fleet that mostly maintains itself, not a demonstration of every Nix feature. When in doubt, choose simplicity.

**Documentation is comprehensive**: Almost every question has an answer in these docs. Use them.

For detailed technical information, see ARCHITECTURE.md.
For current tasks and decisions, see TODO.md.
For project overview, see README.md.
