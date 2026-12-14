# Pattern: Distributed Builds Setup

**Category**: Workflow

**Status**: Optional (Post-Stability)

## Problem

Some machines are too slow to build their own NixOS configurations:
- Router (fanless N100, limited CPU)
- Proxmox VMs (resource-constrained)
- Raspberry Pi or ARM devices
- Edge box (t4g.nano, 0.5 vCPU)

Building on these machines takes 10-30+ minutes. Deploying becomes painful.

## Pattern

Designate one powerful machine (desktop) as a central builder. Slow machines offload builds to it via SSH.

**Roles**:
- **Builder** (desktop): Accepts build requests, runs Nix builds, returns closures
- **Client** (router, VMs, edge): Offloads builds to builder via SSH

### On the Builder (Desktop)

```nix
// modules/hosts/desktop/default.nix
{ keys, ... }: {
  # Create dedicated build user
  users.users.nixbuild = {
    isNormalUser = true;
    description = "Remote Nix builder";

    # Allow SSH from build clients
    openssh.authorizedKeys.keys = [
      keys.hosts.router
      keys.hosts.edge
      # Any other slow machines
    ];
  };

  # Trust nixbuild user (can add to store)
  nix.settings.trusted-users = [ "nixbuild" ];

  # Builder should use substituters itself (faster)
  nix.settings.builders-use-substitutes = true;

  # Optional: limit build resources
  nix.settings.max-jobs = 8;  # Don't starve desktop user
  nix.settings.cores = 4;     # Per-job core limit
}
```

**SSH Key for Builder**:

```bash
# On desktop, as nixbuild user
sudo -u nixbuild ssh-keygen -t ed25519 -f /home/nixbuild/.ssh/id_ed25519 -N ""

# Public key goes in keys.nix (for clients to verify host)
cat /home/nixbuild/.ssh/id_ed25519.pub
```

### On the Client (Router)

```nix
// modules/hosts/router/default.nix
{ ... }: {
  nix.distributedBuilds = true;

  nix.buildMachines = [{
    hostName = "desktop.lab";
    sshUser = "nixbuild";
    sshKey = "/root/.ssh/id_builder";  # Client's SSH key
    systems = [ "x86_64-linux" ];      # Architectures builder supports
    maxJobs = 4;                       # Parallel builds on builder
    speedFactor = 2;                   # Priority (higher = prefer this builder)
    supportedFeatures = [
      "nixos-test"
      "benchmark"
      "big-parallel"
      "kvm"
    ];
    mandatoryFeatures = [];
  }];

  # Use substituters even during builds (faster)
  nix.settings.builders-use-substitutes = true;

  # Optional: prefer remote builds
  nix.settings.max-jobs = 0;  # Don't build locally
}
```

**SSH Key for Client**:

```bash
# On router, as root
ssh-keygen -t ed25519 -f /root/.ssh/id_builder -N ""

# Add public key to desktop's nixbuild authorized_keys (already done via Nix config above)
```

**Test the Connection**:

```bash
# On router
ssh -i /root/.ssh/id_builder nixbuild@desktop.lab

# Should connect without password
# If it works, distributed builds will work
```

### Build Flow

1. Router runs `nixos-rebuild` or receives deploy
2. Nix sees `distributedBuilds = true`, checks `buildMachines`
3. Nix SSHs to `desktop.lab` as `nixbuild`
4. Desktop builds the derivation
5. Desktop sends closure back to router
6. Router activates

**Time savings**:
- Before: 15 min build on router
- After: 2 min build on desktop + 30s transfer = 2.5 min total

## Example

### Complete Builder Setup

```nix
// modules/roles/builder.nix (on desktop)
{ config, lib, keys, ... }:

let
  cfg = config.my.builder;
in {
  options.my.builder = {
    enable = lib.mkEnableOption "central build server";

    allowedClients = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "SSH keys of allowed build clients";
    };

    maxJobs = lib.mkOption {
      type = lib.types.int;
      default = 8;
      description = "Maximum parallel builds";
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.nixbuild = {
      isNormalUser = true;
      description = "Remote Nix builder";
      openssh.authorizedKeys.keys = cfg.allowedClients;
    };

    nix.settings = {
      trusted-users = [ "nixbuild" ];
      builders-use-substitutes = true;
      max-jobs = cfg.maxJobs;
    };

    # Firewall: allow SSH from LAN only
    networking.firewall.interfaces.lan.allowedTCPPorts = [ 22 ];
  };
}
```

**Usage**:

```nix
// modules/hosts/desktop/default.nix
{
  my.builder = {
    enable = true;
    allowedClients = [
      keys.hosts.router
      keys.hosts.edge
    ];
    maxJobs = 8;
  };
}
```

### Complete Client Setup

```nix
// modules/roles/build-client.nix (on router, edge, etc.)
{ config, lib, ... }:

let
  cfg = config.my.build-client;
in {
  options.my.build-client = {
    enable = lib.mkEnableOption "use remote builder";

    builderHost = lib.mkOption {
      type = lib.types.str;
      default = "desktop.lab";
      description = "Hostname of builder";
    };

    builderUser = lib.mkOption {
      type = lib.types.str;
      default = "nixbuild";
    };

    localBuilds = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Allow local builds as fallback";
    };
  };

  config = lib.mkIf cfg.enable {
    nix.distributedBuilds = true;

    nix.buildMachines = [{
      hostName = cfg.builderHost;
      sshUser = cfg.builderUser;
      sshKey = "/root/.ssh/id_builder";
      systems = [ "x86_64-linux" ];
      maxJobs = 8;
      speedFactor = 2;
      supportedFeatures = [ "nixos-test" "benchmark" "big-parallel" "kvm" ];
    }];

    nix.settings = {
      builders-use-substitutes = true;
      max-jobs = lib.mkIf (!cfg.localBuilds) 0;  # Force remote builds
    };
  };
}
```

**Usage**:

```nix
// modules/hosts/router/default.nix
{
  my.build-client.enable = true;
  # Uses desktop.lab by default
}
```

## Rules

### When to Enable

✅ **Enable distributed builds when**:
- Machines take >5 minutes to build
- You have a powerful, always-on desktop/server
- You deploy frequently (>1x/day)
- Build times are a pain point

❌ **Don't enable if**:
- Machines build fast enough (<3 min)
- Desktop isn't always available
- You rarely deploy
- Network bandwidth is limited

### Security Considerations

**Builder is trusted**:
- Builder can inject malicious code into closures
- Only use trusted machines as builders
- Builder should be on your LAN (not public internet)

**Client SSH key**:
- Client's SSH key is stored on client (in `/root/.ssh/`)
- Compromised client = can build on desktop (but can't access client's secrets)
- Use dedicated SSH key (`id_builder`), not host key

**Network**:
- Builder should only accept SSH from LAN
- Use firewall rules to restrict

### Performance Tuning

**maxJobs**:
- Set to ~cores / 2 on builder (leave resources for desktop use)
- Don't starve the desktop user

**speedFactor**:
- Higher = prefer this builder
- Use `2` if builder is 2x faster than client

**builders-use-substitutes**:
- `true` = builder pulls from cache (much faster)
- `false` = builder builds everything (slower)

## Pitfalls

### Pitfall 1: SSH Key Not Authorized

```bash
# Client tries to build
nix build .#nixosConfigurations.router.config.system.build.toplevel

# ERROR: Permission denied (publickey)
```

**Cause**: Client's SSH key not in builder's `nixbuild` authorized_keys.

**Fix**:
1. Check builder's authorized_keys: `cat /home/nixbuild/.ssh/authorized_keys`
2. Add client's public key via Nix config
3. Deploy to builder

### Pitfall 2: max-jobs = 0 Without Builder

```nix
// ❌ Router can't build locally or remotely
{
  nix.settings.max-jobs = 0;  // Disabled local builds
  # But no buildMachines configured
}

# ERROR: cannot build derivation ... because there are no builders
```

**Fix**: Either set `max-jobs > 0` or configure `buildMachines`.

### Pitfall 3: Builder Not Always Available

```nix
// Router offloads to desktop
{
  nix.distributedBuilds = true;
  nix.buildMachines = [{ hostName = "desktop.lab"; ... }];
  nix.settings.max-jobs = 0;  // Can't build locally
}

# Desktop is off or suspended
# Router can't build anything

# ERROR: cannot connect to desktop.lab
```

**Fix**: Allow local builds as fallback:

```nix
{
  nix.settings.max-jobs = 2;  // Slow fallback builds
  # Or wake desktop on demand (WoL)
}
```

### Pitfall 4: Not Using Substituters

```nix
// ❌ Builder doesn't use cache
{
  nix.settings.builders-use-substitutes = false;  // Default
}

# Builder rebuilds everything from source (slow)
```

**Fix**: Enable substituters:

```nix
{
  nix.settings.builders-use-substitutes = true;
}
```

## Monitoring

Check build stats:

```bash
# On builder (desktop)
nix-store --gc --print-dead  # See what builds left behind
journalctl -u nix-daemon -f  # Watch builds

# On client (router)
nix-store --query --requisites /run/current-system | wc -l  # Closure size
```

**Metrics** (optional):

```nix
# Prometheus exporter for Nix builds
services.prometheus.exporters.nix = {
  enable = true;
};
```

Dashboards:
- Builds per day
- Build time (local vs remote)
- Closure sizes

## Benefits

1. **Faster deploys**: Router deploys in 2.5 min instead of 15 min
2. **Resource efficiency**: Powerful desktop does builds, weak machines just activate
3. **Better UX**: Less waiting, more iterating
4. **Fallback**: Can still build locally if builder is down (if max-jobs > 0)

## Summary

**Distributed builds** = Slow machines offload to fast desktop

**Setup**: Builder accepts SSH builds, client configures `buildMachines`

**When**: After stability gate, when build times are a problem

**Don't**: Add complexity before you need it

## Related

- [Pattern: Deployment Progression](deployment-progression.md) - Phase 3 uses distributed builds
- [deployment.md](../deployment.md) - Overall deployment strategy
- [ARCHITECTURE.md - Update Flow](../../ARCHITECTURE.md#update-flow) - Where distributed builds fit
