# Pattern: Deployment Progression

**Category**: Workflow

**Status**: Active

## Problem

There are multiple ways to deploy NixOS configurations:
- `nixos-rebuild` (built-in, simple)
- `deploy-rs` (better tooling, magic rollback)
- `colmena` (alternative to deploy-rs)
- Custom scripts

Starting with the most complex tool adds unnecessary overhead during initial development. Starting with manual SSH adds toil.

## Pattern

Progress through deployment methods as complexity grows:

**Phase 0-1** (building): `nixos-rebuild` with `--build-host` = `--target-host`
**Phase 2-3** (CI/CD): `deploy-rs` with magic rollback
**Post-stability** (optional): Distributed builds for slow machines

### Phase 0-1: nixos-rebuild

Simple, built-in, no additional dependencies.

**From laptop** (the "root machine"):

```bash
# Deploy to homelab (builds on homelab)
nixos-rebuild switch \
  --flake .#homelab \
  --target-host root@homelab \
  --build-host root@homelab

# Deploy to router (builds on router)
nixos-rebuild switch \
  --flake .#router \
  --target-host root@router \
  --build-host root@router
```

**Key flags**:
- `--flake .#<host>` - Use this flake's host configuration
- `--target-host` - SSH to this host to activate
- `--build-host` - SSH to this host to build (self-building)

**Why `--build-host` = `--target-host`**:
- Each machine builds itself (no copying large closures)
- Laptop doesn't need resources to build every machine
- Simpler: one SSH connection, one command

**For sudo user instead of root**:

```bash
nixos-rebuild switch \
  --flake .#homelab \
  --target-host deploy@homelab \
  --build-host deploy@homelab \
  --use-remote-sudo  # Or --sudo in newer versions
```

**Simple deploy script**:

```bash
#!/usr/bin/env bash
# deploy.sh

set -e

HOSTS=("homelab" "router" "edge")

for host in "${HOSTS[@]}"; do
  echo "Deploying to $host..."
  nixos-rebuild switch \
    --flake ".#$host" \
    --target-host "root@$host" \
    --build-host "root@$host"
done
```

**When to use**: Phases 0-1, manual testing, single-machine deploys.

### Phase 2-3: deploy-rs

Better tooling, magic rollback, profiles.

**Add deploy-rs to flake**:

```nix
// flake.nix
{
  inputs.deploy-rs.url = "github:serokell/deploy-rs";
}
```

**Configure deploy**:

```nix
// modules/flake/deploy.nix
{ inputs, ... }: {
  flake.deploy = {
    sshUser = "deploy";
    user = "root";

    remoteBuild = true;  # Same as --build-host in nixos-rebuild

    nodes = {
      homelab = {
        hostname = "homelab.lab";
        profiles.system = {
          path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos
            inputs.self.nixosConfigurations.homelab;
        };
      };

      router = {
        hostname = "router.lab";
        profiles.system = {
          path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos
            inputs.self.nixosConfigurations.router;

          # Router-specific: magic rollback
          magicRollback = true;
          autoRollback = true;
        };
      };

      edge = {
        hostname = "edge.example.com";
        profiles.system = {
          path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos
            inputs.self.nixosConfigurations.edge;
        };
      };
    };
  };
}
```

**Deploy**:

```bash
# All hosts
nix run .#deploy

# One host
nix run .#deploy -- .#homelab

# Router with magic rollback
nix run .#deploy -- .#router --magic-rollback --confirm-timeout 180
```

**Magic rollback**:
- Router applies config
- You have 180 seconds to SSH in and run `deploy-rs confirm`
- If you don't confirm, it auto-reverts to previous generation
- Perfect for risky changes (router, remote servers)

**When to use**: Phase 2+ (CI/CD), remote hosts, risky changes.

### Phase 3+: Distributed Builds (Optional)

For machines too slow to build themselves (router, VMs), use the desktop as a central builder.

**On desktop** (builder):

```nix
// modules/hosts/desktop/default.nix
{
  # Allow remote builds
  nix.settings.trusted-users = [ "nixbuild" ];

  # Create build user
  users.users.nixbuild = {
    isNormalUser = true;
    openssh.authorizedKeys.keys = [
      keys.hosts.router   # Router can SSH in as nixbuild
      keys.hosts.homelab  # Homelab can too (as fallback)
    ];
  };

  # Builder pulls from cache itself (faster)
  nix.settings.builders-use-substitutes = true;
}
```

**On router** (build client):

```nix
// modules/hosts/router/default.nix
{
  nix.distributedBuilds = true;

  nix.buildMachines = [{
    hostName = "desktop.lab";
    sshUser = "nixbuild";
    sshKey = "/root/.ssh/id_builder";
    system = "x86_64-linux";
    maxJobs = 4;
    speedFactor = 2;
    supportedFeatures = [ "nixos-test" "benchmark" "big-parallel" "kvm" ];
  }];

  # Offload builds to desktop
  nix.settings.builders-use-substitutes = true;
}
```

**SSH key for builder**:

```bash
# On router
ssh-keygen -t ed25519 -f /root/.ssh/id_builder -N ""

# Add public key to desktop's nixbuild user authorized_keys
```

**When to use**: Post-stability, slow machines, many VMs.

**Don't use if**: Machines build fast enough (<5 min), adds complexity.

## Example

### Phase 0: Manual Testing

```bash
# On laptop
cd ~/config

# Test build locally
nix build .#nixosConfigurations.homelab.config.system.build.toplevel

# Deploy to homelab
nixos-rebuild switch \
  --flake .#homelab \
  --target-host root@homelab \
  --build-host root@homelab
```

### Phase 1: Script for Multiple Hosts

```bash
#!/usr/bin/env bash
# deploy.sh

HOSTS=("homelab" "desktop" "edge")

for host in "${HOSTS[@]}"; do
  echo "==> Deploying to $host"
  nixos-rebuild switch \
    --flake ".#$host" \
    --target-host "root@$host.lab" \
    --build-host "root@$host.lab" \
    || echo "Failed to deploy to $host"
done
```

### Phase 2: deploy-rs with CI

**Deploy from laptop**:

```bash
nix run .#deploy
```

**Deploy from CI**:

```yaml
// .github/workflows/deploy.yml
- name: Deploy to edge
  run: |
    nix run .#deploy -- .#edge
```

**Router (manual trigger)**:

```bash
# Manually triggered (too risky for auto-deploy)
nix run .#deploy -- .#router --magic-rollback --confirm-timeout 180

# Then within 3 minutes:
ssh root@router
deploy-rs confirm  # Or let it auto-revert if broken
```

### Phase 3: Distributed Builds

**Desktop builds for router**:

```nix
// Router uses desktop as builder
nix.buildMachines = [{
  hostName = "desktop.lab";
  sshUser = "nixbuild";
  system = "x86_64-linux";
  maxJobs = 4;
}];
```

Deploy still happens to router:

```bash
# Router builds on desktop, activates on router
nix run .#deploy -- .#router
```

## Rules

### Start Simple

✅ **Phase 0-1**: Use `nixos-rebuild`
- No extra dependencies
- Easy to understand
- Works for 1-5 machines

❌ **Don't** start with:
- deploy-rs (before you need it)
- Distributed builds (adds complexity)
- Custom deployment orchestration

### Migrate When Needed

**Migrate to deploy-rs when**:
- You have CI/CD (Phase 2+)
- You need magic rollback (router)
- You deploy often (>1x/day)
- You want better deploy tooling

**Add distributed builds when**:
- Machines take >5 min to build
- You have many VMs
- Desktop is idle (can handle builds)

**Don't migrate if**:
- Current solution works fine
- Adding complexity without benefit

### Keep nixos-rebuild as Fallback

Even with deploy-rs, keep the ability to deploy via `nixos-rebuild`:

```bash
# If deploy-rs breaks, fallback to nixos-rebuild
nixos-rebuild switch \
  --flake .#homelab \
  --target-host root@homelab \
  --build-host root@homelab
```

## Pitfalls

### Pitfall 1: Building on Laptop

```bash
# ❌ Laptop builds everything (slow, large transfers)
nixos-rebuild switch \
  --flake .#homelab \
  --target-host root@homelab
  # Missing --build-host, defaults to local build
```

Laptop builds the homelab closure (takes minutes), then copies it over SSH (takes more minutes).

**Fix**: Add `--build-host root@homelab`

### Pitfall 2: Forgetting SSH Setup

```bash
# ❌ Can't SSH to target
nixos-rebuild switch \
  --flake .#homelab \
  --target-host root@homelab \
  --build-host root@homelab

# ERROR: ssh: connect to host homelab port 22: Connection refused
```

**Fix**:
1. Ensure SSH is enabled on target
2. Add your key to authorized_keys (or use password)
3. Test: `ssh root@homelab`

### Pitfall 3: Deploy Without Testing

```bash
# ❌ Deploy untested config to production
vim modules/hosts/router/default.nix
git commit -m "fix router"
nix run .#deploy -- .#router

# Router breaks internet for whole house
```

**Fix**: Always test first

```bash
# Test build locally
nix build .#nixosConfigurations.router.config.system.build.toplevel

# Or VM test
nixos-rebuild build-vm --flake .#router

# Then deploy with magic rollback
nix run .#deploy -- .#router --magic-rollback --confirm-timeout 180
```

### Pitfall 4: Over-Engineering Early

```nix
// ❌ Phase 0, already setting up distributed builds
{
  nix.distributedBuilds = true;
  nix.buildMachines = [ /* complex config */ ];
}

# Adds complexity before you need it
# Harder to debug when things break
```

**Fix**: Start simple (nixos-rebuild), add complexity only when needed.

## Summary

**Start simple**: `nixos-rebuild` with self-building hosts

**Add tooling**: `deploy-rs` when you have CI/CD or need magic rollback

**Optimize later**: Distributed builds only if machines are too slow

**Keep fallbacks**: Always be able to deploy via `nixos-rebuild`

## Related

- [deployment.md](../deployment.md) - Full CI/CD pipeline documentation
- [provisioning.md](../provisioning.md) - Initial host setup before deploying
- [troubleshooting.md](../troubleshooting.md#deployment-issues) - Deploy debugging
