# ADR-002: Roles and Features Pattern

**Status**: Accepted

**Date**: 2026-11-12

## Context

A fleet of machines needs shared configuration (development tools, shell config, monitoring) but also differences:
- Laptop: mobile, encrypted, pulls updates
- Desktop: stationary, gaming, GPU passthrough
- Homelab: server, runs services, self-updates
- Router: network gateway, firewall, NAT
- Edge: cloud instance, minimal footprint

Pure composition (only features, no roles) leads to duplication. Each workstation would need:
```nix
{
  my.dev.enable = true;
  my.desktop.enable = true;
  services.pipewire.enable = true;
  # ... 50 more lines of baseline config duplicated across laptop and desktop
}
```

Pure inheritance (deep hierarchy) is hard to reason about and leads to "diamond problem" issues.

## Decision

Every host has **exactly one role** (what the machine is) plus **feature toggles** (what's on it).

### Roles

Mutually exclusive, one per host:
- `workstation` - Interactive machines (laptop, desktop)
- `server` - Homelab and service hosts
- `router` - Network gateway
- `edge` - Cloud instances
- `installer` - USB/netboot rescue environment

Roles provide baseline configuration for that class of machine.

### Features

Opt-in modules with `enable` flags:
- `gaming` - Steam, gamemode, etc.
- `dev` - Development toolchains
- `monitoring` - Prometheus exporters
- `headscale` - Tailscale coordination server
- etc.

Features are enabled explicitly per host.

### Pattern

**Role module** (`modules/roles/workstation.nix`):
```nix
{ config, lib, ... }: {
  options.my.role = lib.mkOption {
    type = lib.types.enum [ "workstation" "server" "router" "edge" "installer" ];
  };

  config = lib.mkIf (config.my.role == "workstation") {
    # Baseline for all workstations
    services.pipewire.enable = lib.mkDefault true;
    my.desktop.enable = lib.mkDefault true;
    my.dev.enable = lib.mkDefault true;
    # ...
  };
}
```

**Feature module** (`modules/features/gaming.nix`):
```nix
{ config, lib, pkgs, ... }:
let
  cfg = config.my.gaming;
in {
  options.my.gaming.enable = lib.mkEnableOption "gaming setup";

  config = lib.mkIf cfg.enable {
    programs.steam.enable = true;
    programs.gamemode.enable = true;
    # ...
  };
}
```

**Host config** (`modules/hosts/desktop/default.nix`):
```nix
{ ... }: {
  my.role = "workstation";  # Gets workstation baseline

  # Enable features
  my.gaming.enable = true;
  my.dev.enable = true;
  my.dev.languages = [ "go" "rust" ];
}
```

## Options Considered

### Option A: Pure Composition (Only Features)

Every aspect is a feature, no roles.

**Pros**:
- Maximal flexibility
- No hidden baseline

**Cons**:
- Massive duplication (laptop and desktop repeat 50+ lines of baseline)
- Easy to forget critical baseline config
- Unclear what a "workstation" is (scattered across many features)

**Verdict**: Rejected. Too much duplication.

### Option B: Deep Inheritance

Hierarchy like `base → workstation → laptop` and `base → workstation → desktop`.

**Pros**:
- Code reuse via inheritance

**Cons**:
- Hard to reason about (where is this option defined?)
- Diamond problem (if a host needs properties from two branches)
- Fragile (change in base affects everything)

**Verdict**: Rejected. Too complex and fragile.

### Option C: Roles + Features (chosen)

One role per host, features on top.

**Pros**:
- Clear identity (host is a "workstation" with "gaming" feature)
- Baseline config centralized (role module)
- Minimal duplication
- Easy to understand ("what is this machine?")

**Cons**:
- Role choice is mutually exclusive (can't be both workstation and server)
- Baseline is implicit (must read role module to know what's included)

**Verdict**: Best balance of clarity and code reuse.

## Rationale

### Why roles?

1. **Clarity**: A host's role immediately communicates its purpose. "This is a workstation" is clearer than "this has features A, B, C, D, E, F...".

2. **Baseline reuse**: All workstations share 80% of config. Roles capture that 80%.

3. **Reduced duplication**: Laptop and desktop both get workstation baseline automatically.

4. **Easier onboarding**: New contributors see `my.role = "workstation"` and understand the host's purpose.

### Why features?

1. **Opt-in functionality**: Not all workstations need gaming. Not all servers need monitoring (during initial setup).

2. **Composability**: Features can be mixed and matched independently.

3. **Reusability**: A feature (e.g., `monitoring`) can be used on multiple roles (workstation, server, edge).

4. **Clear scope**: Each feature is self-contained and cohesive.

### When to create a feature vs. put in role?

**Create a feature if**:
- Functionality is optional (not all hosts of this role need it)
- Functionality is reusable (might be needed on other roles or hosts)
- Functionality is cohesive (single conceptual unit)

**Put in role if**:
- Every host of this role needs it
- It's fundamental to the role's purpose

**Put in host config if**:
- Specific to one host only
- One-off configuration

## Consequences

### Positive

- **Clear host identity**: `my.role = "workstation"` immediately conveys purpose
- **Reduced duplication**: Baseline is centralized in role module
- **Easy to add hosts**: Copy existing host of the same role, adjust features
- **Readable configs**: Host files are short and focused

### Negative

- **Implicit baseline**: Must read role module to know what's included
- **Mutually exclusive roles**: Can't be both workstation and server (but this is rarely needed)
- **One more abstraction**: Adds the concept of "role" on top of NixOS modules

### Mitigation

- **Documentation**: Role baselines documented in ARCHITECTURE.md
- **Searchable**: `grep "my.role == \"workstation\"" modules/roles/` shows what's in the role
- **Use `mkDefault`**: Role baseline uses `lib.mkDefault` so hosts can override

## Examples

### Laptop (workstation + admin)

```nix
{ ... }: {
  my.role = "workstation";
  my.admin.enable = true;  # Deploy and agenix access
}
```

Gets:
- Workstation baseline (pipewire, desktop, dev tools)
- Admin tools (deploy-rs, agenix, signing key)

### Desktop (workstation + gaming)

```nix
{ ... }: {
  my.role = "workstation";
  my.gaming.enable = true;
}
```

Gets:
- Workstation baseline
- Gaming (Steam, gamemode, etc.)

### Homelab (server + monitoring + services)

```nix
{ ... }: {
  my.role = "server";
  my.monitoring.enable = true;
  my.headscale.enable = true;
}
```

Gets:
- Server baseline (automatic updates, containers, etc.)
- Monitoring (Prometheus, Grafana, Loki)
- Headscale (Tailscale coordinator)

## Related Decisions

- ADR-001: Flake-Parts and Import-Tree (enables auto-discovery of role and feature modules)
- ADR-003: Hardware Abstraction Layer (roles consume `my.hardware` for portable configs)

## References

- [NixOS module system](https://nixos.org/manual/nixos/stable/#sec-writing-modules)
- Similar patterns in NixOps, Colmena, and other NixOS fleet management tools
