# Architecture

This document describes the technical design, patterns, and decisions behind the centralized NixOS infrastructure.

## Table of Contents

- [Design Principles](#design-principles)
- [Repository Structure](#repository-structure)
- [Roles and Features](#roles-and-features)
- [Hardware Abstraction](#hardware-abstraction)
- [Source of Truth](#source-of-truth)
- [Update Flow](#update-flow)
- [Build Security](#build-security)
- [Networking Architecture](#networking-architecture)
- [Service Isolation](#service-isolation)
- [Storage Strategy](#storage-strategy)
- [Secrets Management](#secrets-management)
- [Observability](#observability)

## Design Principles

Every architectural decision follows these seven rules:

### 1. Everything is Declared

Nothing gets changed by hand on a machine. All configuration lives in this repository as Nix code. Manual SSH sessions are for observation only (reading logs, checking status), never for making changes.

**Implication**: If a change can't be expressed in Nix, it probably shouldn't be made. This excludes hand-tuning configs, one-off scripts, and "temporary" fixes.

### 2. One Source of Truth

The repository is the only place machines take changes from. Forgejo on the homelab is the canonical source; GitHub is a read-only mirror.

**Implication**: No `nixos-rebuild switch` pointing at local working directories in production. All deploys come from a committed, pushed, CI-validated state.

### 3. Smallest Platform That Works

Off-the-shelf tools over custom scripts. About five flake inputs, not twenty.

**Examples**:
- Use built-in NixOS modules (`networking.nat`, `services.caddy`) over custom networking code
- Use `deploy-rs` over a custom deployment tool
- Use `agenix` over a custom secrets solution

**When to write code**: Only when the task is truly unique to this infrastructure and no existing tool fits.

### 4. Stable by Default

NixOS stable channel for critical hosts (router, homelab, edge), with a monthly `flake.lock` update and a release upgrade twice a year. Workstations may track `nixos-unstable`; the laptop currently does (see TODO.md Decision Log 2026-12-31). `system.stateVersion` stays at the release the host was installed with (25.05) and does not change with the channel.

**Rationale**: Stability over bleeding-edge features. This is a production fleet, not a testing ground.

**Exceptions**: The laptop may use unstable packages for dev tools via overlays, but the system channel stays stable.

### 5. Breakage is Cheap

CI builds every host before anything deploys. Rollbacks are one command or one reboot.

**Mechanisms**:
- `nix flake check` runs on every commit
- Every host is built in CI before deployment
- Boot menu keeps all NixOS generations
- `deploy-rs` magic rollback catches deploy failures
- Hardware watchdog reboots hung router

**Goal**: Make it safe to try changes. Fear of breaking things is the enemy of iteration.

### 6. Config Uses Names I Control

Interfaces are named by MAC (`wan`, `lan`), disks by ID, services by DNS name. Kernel-assigned names like `ens3` or `/dev/sda` never appear in config.

**Why**: Portability. A config should work if the hardware changes (new NIC, disk reordered) or the machine is cloned.

**Implementation**:
```nix
# Host config declares hardware facts
my.hardware = {
  disk = "/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_...";
  nics.lan = "aa:bb:cc:dd:ee:ff";
};

# Shared module converts to systemd network names
systemd.network.links."10-lan" = {
  matchConfig.MACAddress = cfg.hardware.nics.lan;
  linkConfig.Name = "lan";
};
```

### 7. Config and State Are Separate

Config lives in git. State lives in `/srv/state` and backups.

**Config**: Nix files, secrets (encrypted), anything that describes "how the system should be."

**State**: Databases, media files, logs, caches, anything that accumulates during operation.

**Implication**: Rebuilding a machine from config should require only the git repo and the backups. The Nix store is ephemeral.

## Repository Structure

The repository uses **flake-parts** for modular flake organization and **import-tree** for automatic module discovery.

### Flake-Parts

[flake-parts](https://flake.parts/) is used to organize the flake's outputs. Each concern is a module under `flake-parts/`, loaded by an explicit `imports` list in `flake.nix`. Hosts are defined in `flake-parts/machines.nix`:

```nix
# flake.nix (outputs excerpt)
outputs = inputs @ { self, flake-parts, ... }:
  flake-parts.lib.mkFlake { inherit inputs; } {
    imports = [
      ./flake-parts/devshell.nix
      ./flake-parts/formatter.nix
      ./flake-parts/checks.nix
      ./flake-parts/machines.nix
    ];
  };
```

Each file under `flake-parts/` defines one output:
- `flake-parts/devshell.nix` - Defines `devShells`
- `flake-parts/formatter.nix` - Defines `formatter`
- `flake-parts/checks.nix` - Defines `checks` (tests, lints)

Packages live in `packages/` rather than under `flake-parts/`.

### Import-Tree (planned, not in use)

Not yet in the flake. Imports are currently explicit in `flake.nix` and in each role.

[import-tree](https://github.com/nix-community/import-tree) would automatically discover and import every `.nix` file under a directory. No manual import lists.

```nix
# modules/default.nix
{ import-tree, ... }:
{
  imports = import-tree.mkImportTree ./. { };
}
```

Every file under `modules/roles/`, `modules/features/`, `modules/hosts/` is automatically imported. Adding a new feature is just creating a new file; no need to add it to a list anywhere.

**Constraints**:
- Every `.nix` file must be a valid NixOS module (a function returning an attrset with `options`, `config`, `imports`, etc.)
- Files that need to be excluded get a `.nix.disabled` extension

### Directory Layout

```
# Planned layout. Implemented parts are listed in src/README.md.
src/
├── flake.nix              # Flake inputs and imports
├── flake-parts/           # Flake-parts modules: devShells, formatter, checks
├── hosts/                 # Hardware facts per machine
├── roles/                 # One role per host
│   ├── workstation.nix
│   ├── server.nix
│   ├── router.nix
│   ├── edge.nix
│   └── installer.nix
├── features/              # Toggleable features
│   ├── gaming.nix
│   ├── dev.nix
│   ├── monitoring.nix
│   ├── headscale.nix
│   └── ...
├── home/                  # home-manager configurations
│   ├── common/            # Cross-platform (Linux + macOS)
│   │   ├── zsh.nix
│   │   ├── nvim.nix
│   │   ├── tmux.nix
│   │   └── git.nix
│   └── desktop/           # NixOS desktop only
│       ├── niri.nix
│       ├── eww.nix
│       └── rofi.nix
├── hosts/                 # Per-host configuration
│   ├── laptop/
│   │   ├── default.nix    # Host config: role, features, hardware facts
│   │   └── facter.json    # nixos-facter hardware report
│   ├── desktop/
│   ├── homelab/
│   ├── router/
│   ├── edge/
│   └── installer/
└── _config/               # Raw dotfiles for tools without Nix options
    ├── eww/
    ├── rofi/
    └── ...
```

## Roles and Features

Every host has **exactly one role** (what the machine is) plus **feature toggles** (what's on it).

### Why Roles?

Attempting to compose a machine from only features leads to config duplication. For example, both `laptop` and `desktop` would need:

```nix
{ config, lib, ... }: {
  my.dev.enable = true;
  my.desktop.enable = true;
  services.pipewire.enable = true;
  programs.steam.enable = true;  # Maybe only desktop?
  services.xserver.enable = false;
  # ... 50 more lines of baseline config
}
```

With roles:

```nix
# modules/roles/workstation.nix
{ config, lib, ... }: {
  options.my.role = lib.mkOption { type = lib.types.enum [ "workstation" "server" "router" "edge" "installer" ]; };

  config = lib.mkIf (config.my.role == "workstation") {
    # Baseline for all workstations
    services.pipewire.enable = lib.mkDefault true;
    my.desktop.enable = lib.mkDefault true;
    my.dev.enable = lib.mkDefault true;
    # ...
  };
}

# modules/hosts/laptop/default.nix
{ ... }: {
  my.role = "workstation";  # Gets all the baseline
  my.admin.enable = true;   # Add admin feature
  # Done
}
```

### Role Definitions

| Role | Purpose | Baseline Includes |
|------|---------|-------------------|
| `workstation` | Interactive machines (laptop, desktop) | Pipewire, desktop environment, development tools, user accounts |
| `server` | Homelab and service hosts | Monitoring, Headscale, container runtime, automatic updates |
| `router` | Network gateway | NAT, nftables firewall, dnsmasq, VLAN support, hardware watchdog |
| `edge` | Cloud instances | Minimal footprint, Headscale, external monitoring |
| `installer` | USB/netboot rescue environment | SSH enabled, mDNS, deploy keys authorized |

### Feature Modules

Features are opt-in modules with an `enable` flag:

```nix
{ config, lib, pkgs, ... }:
let
  cfg = config.my.gaming;
in {
  options.my.gaming = {
    enable = lib.mkEnableOption "gaming setup";
  };

  config = lib.mkIf cfg.enable {
    programs.steam.enable = true;
    programs.gamemode.enable = true;
    environment.systemPackages = with pkgs; [ mangohud gamescope ];
    # ...
  };
}
```

Every feature module is imported on every host (via import-tree), but does nothing until enabled.

### When to Create a New Feature

Create a new feature module when:
- The functionality is **optional** (not all hosts of a role need it)
- The functionality is **cohesive** (a single conceptual unit)
- The functionality is **reusable** (might be needed on more than one host)

Don't create a feature for:
- One-off config that's specific to a single host (put it in the host file)
- Config that every host of a role needs (put it in the role)

### Host Configuration Example

```nix
# modules/hosts/desktop/default.nix
{ ... }: {
  my.role = "workstation";

  # Features
  my.gaming.enable = true;
  my.dev.enable = true;
  my.dev.languages = [ "go" "rust" "python" ];
  my.vm-windows.enable = true;

  # Hardware facts (used by shared modules)
  my.hardware = {
    disk = "/dev/disk/by-id/nvme-Samsung_SSD_980_PRO_1TB_...";
    nics.lan = "aa:bb:cc:dd:ee:ff";
  };

  # Host-specific overrides
  boot.kernelParams = [ "amd_iommu=on" ];  # For GPU passthrough
}
```

## Hardware Abstraction

Hardware facts are **data**, not code. Each host declares its hardware via variables, and shared modules convert those to `disko` configs and systemd network links.

### Problem

Putting hardware directly in config ties the config to specific hardware:

```nix
# Bad: tightly coupled
boot.loader.grub.device = "/dev/sda";
networking.interfaces.ens3.useDHCP = true;
```

If `/dev/sda` becomes `/dev/sdb` (added a disk, BIOS reordered drives), the config breaks. If the NIC's kernel name changes (moved PCIe slot, changed hardware), the config breaks.

### Solution: Hardware as Data

Host declares facts:

```nix
my.hardware = {
  disk = "/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_S64ANJ0TA123456";
  nics.lan = "aa:bb:cc:dd:ee:ff";
  nics.wan = "bb:cc:dd:ee:ff:00";  # Only for routers
};
```

A shared module converts to `disko`:

```nix
# modules/features/disko.nix
{ config, lib, ... }: {
  disko.devices.disk.main = {
    device = config.my.hardware.disk;
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        esp = { size = "512M"; type = "EF00"; content.type = "filesystem"; content.format = "vfat"; content.mountpoint = "/boot"; };
        root = { size = "100%"; content.type = "filesystem"; content.format = "ext4"; content.mountpoint = "/"; };
      };
    };
  };
}
```

Another converts to systemd network renames:

```nix
# modules/features/network-renames.nix
{ config, lib, ... }:
let
  cfg = config.my.hardware.nics;
in {
  systemd.network.links = lib.mapAttrs' (name: mac:
    lib.nameValuePair "10-${name}" {
      matchConfig.MACAddress = mac;
      linkConfig.Name = name;
    }
  ) cfg;
}
```

### Hardware Discovery

Run `nixos-facter` on the target machine to generate `facter.json`:

```bash
nixos-facter -o facter.json
```

The provision script reads this file and asks for clarification:

```
Found NICs:
  aa:bb:cc:dd:ee:ff (Intel I226-V)
  bb:cc:dd:ee:ff:00 (Intel I226-V)

Which is 'wan'? [1-2]: 2
Which is 'lan'? [1-2]: 1
```

Then writes the host config.

## Source of Truth

Forgejo on the homelab is the single source of truth. Only two entities can deploy: **Forgejo CI** and **the laptop**.

### Authority Model

```
                  ┌──────────┐
                  │ Forgejo  │  (homelab)
                  │  (main)  │
                  └────┬─────┘
                       │
           ┌───────────┴───────────┐
           │                       │
      Push mirror             CI pipeline
           │                       │
           v                       v
     ┌──────────┐           ┌──────────────┐
     │  GitHub  │           │ Build + Sign │
     │ (mirror) │           │    Deploy    │
     └──────────┘           └───────┬──────┘
                                    │
                    ┌───────────────┼───────────────┐
                    v               v               v
               Desktop          Edge Box        Homelab
              (via WoL)        (direct)        (timer)
```

**Laptop** can also deploy directly, bypassing CI:
- For emergency fixes when the homelab is down
- During initial setup before CI exists
- Must have uncommitted changes (`--force` flag required)

### Keys and Trust

`keys.nix` defines the authorities:

```nix
{
  deploy = {
    forgejo-ci = "ssh-ed25519 AAAAC3...";  # CI runner on homelab
    laptop = "ssh-ed25519 AAAAC3...";      # Admin laptop
  };

  signing = {
    homelab = "cache.lab:ABC123...";
    laptop = "laptop:DEF456...";
  };
}
```

Every host trusts only these keys:

```nix
# Applied to all hosts
nix.settings = {
  trusted-public-keys = with keys.signing; [ homelab laptop ];
  require-sigs = true;
};

users.users.deploy.openssh.authorizedKeys.keys = with keys.deploy; [ forgejo-ci laptop ];
```

**Revoking an authority**: Delete the key from `keys.nix`, commit, and push. The next deployment removes it from every host.

### Why Forgejo Over GitHub

**Pros**:
- Full control: no rate limits, no service outages outside my control
- Self-hosted CI runner: can wake and deploy to LAN machines directly
- Learning: running a real git forge is educational

**Cons**:
- Operational burden: one more service to maintain
- Single point of failure: if the homelab dies, deployments stop (mitigated by laptop deploy)

**Middle ground**: GitHub is the center until the homelab runs. Forgejo is set up in Phase 2 and becomes canonical in Phase 3.

## Update Flow

Changes flow from commit to production through a pipeline that builds, tests, and deploys automatically.

### The Pipeline

1. **Commit** and push to Forgejo (or edit in Forgejo's web UI)
2. **Mirror** to GitHub (push mirror)
3. **CI** (Forgejo Actions or GitHub Actions):
   - `nix flake check` (lint, module checks)
   - Build every host: `nix build .#nixosConfigurations.<host>.config.system.build.toplevel`
   - Push results to cache: `attic push cache:nixos <path>`
   - Sign builds with the homelab signing key
   - Generate SBOM: `sbomnix <path> -o sbom-<host>.json`
   - Scan SBOM: `vulnxscan sbom-<host>.json`
4. **Deploy**:
   - Compare new system path to `currentSystem` on host
   - If unchanged, skip (no unnecessary wake/deploy)
   - If changed:
     - Desktop/edge: `deploy-rs` pushes the new config
     - Desktop: Wake-on-LAN first if asleep
     - Laptop: `comin` pulls on boot/resume
     - Router: Manual job with confirmation
     - Homelab: Updates itself on a timer (can't deploy to the host running CI)

### Per-Host Update Methods

#### Laptop (Pull-based)

Uses [comin](https://github.com/nix-community/comin) to pull from Forgejo over Tailscale:

```nix
services.comin = {
  enable = true;
  remotes = [{
    name = "origin";
    url = "https://git.lab/config.git";
    branches.main.name = "main";
  }];
};
```

Pulls on:
- Boot
- Resume from suspend
- Timer (every 6 hours as a fallback)

**Why pull**: The laptop roams (home, café, offline). It can't reliably receive pushes. Pulling over Tailscale works from anywhere.

#### Desktop (Push-based with WoL)

CI wakes the desktop if it's asleep, then deploys:

```yaml
# .forgejo/workflows/deploy-desktop.yml
- name: Wake desktop
  run: |
    # Send WoL packet from homelab or router
    nix run .#wake-desktop

- name: Wait for wake
  run: |
    for i in {1..30}; do
      if ping -c1 desktop.lab; then exit 0; fi
      sleep 2
    done
    exit 1

- name: Deploy
  run: nix run .#deploy -- .#desktop
```

**Why push + WoL**: The desktop is on LAN, can be woken, and should update immediately when CI passes.

#### Homelab (Timer-based)

Can't use CI to deploy to the host running CI (circular dependency). Instead, a timer:

```nix
systemd.timers.system-update = {
  wantedBy = [ "timers.target" ];
  timerConfig = {
    OnCalendar = "hourly";
    Persistent = true;
  };
};

systemd.services.system-update = {
  serviceConfig.Type = "oneshot";
  script = ''
    cd /srv/config  # Clone of the repo
    git fetch origin
    git reset --hard origin/main
    nixos-rebuild switch --flake .#homelab
  '';
};
```

**Why timer**: Avoids the circular dependency. Homelab updates itself after CI has validated the build.

#### Router (Manual Approval)

Changing the router can break internet for the whole house. Requires manual approval:

```yaml
# .forgejo/workflows/deploy-router.yml
- name: Deploy router
  if: github.event_name == 'workflow_dispatch'  # Manual trigger only
  run: nix run .#deploy -- .#router --magic-rollback --confirm-timeout 180
```

`--magic-rollback`: If the new config doesn't confirm success within 180 seconds, the host automatically rolls back.

**How to deploy**:
1. CI builds and validates the router config
2. Manually trigger the deploy job
3. Router applies the config
4. Test connectivity (ping, browse web, check Tailscale)
5. If it works, SSH in and run `deploy-rs confirm` within 3 minutes
6. If it's broken, do nothing; it auto-reverts

#### Edge (Push-based)

Standard `deploy-rs` push from CI. The edge box is always reachable (public IP + Tailscale).

### Build Signing and Verification

Every host verifies that builds come from trusted keys:

```nix
nix.settings = {
  substituters = [ "https://cache.lab" ];  # Homelab cache only
  trusted-public-keys = [ "lab:..." "laptop:..." ];
  require-sigs = true;
};
```

CI signs builds:

```bash
nix store sign --key-file /run/agenix/cache-signing-key <path>
```

**Why**: Prevents a compromised cache or GitHub mirror from serving malicious builds. Only the homelab and laptop have signing keys.

### Commit Tracking

Every system is stamped with its commit:

```nix
system.configurationRevision = inputs.self.rev or "dirty";
```

Grafana dashboard queries:

```promql
node_systemd_unit_info{name="nixos-version"}
```

And shows:
- Which commit each host runs
- Whether it's dirty (built from uncommitted changes)
- When it last updated

## Build Security

### Threat Model

**Trusted**:
- This repository (after code review)
- Nixpkgs (via nixpkgs trusted keys)
- The homelab and laptop signing keys

**Untrusted**:
- GitHub (could serve malicious code if compromised)
- The cache (could serve malicious builds)
- Intermediate networks (could MITM cache fetches)

### Mitigations

1. **Require signatures**: `require-sigs = true` on all hosts
2. **Limit trusted keys**: Only homelab and laptop can sign
3. **Disable local builds**: `max-jobs = 0` on non-admin machines (they must use signed builds from the cache)
4. **Deploy keys are read-only**: GitHub deploy key (if used) has read-only access
5. **CI validates before deploy**: `nix flake check` catches errors early

### Supply Chain Scanning

CI generates an SBOM (Software Bill of Materials) and scans for CVEs:

```bash
sbomnix /nix/store/<system> -o sbom.json
vulnxscan sbom.json
```

**Caveat**: nixpkgs often backports CVE fixes without changing version numbers, so scans show false positives. Results are "worth a look," not gospel.

### Break-Glass: Laptop Deploy

If Forgejo is down, the laptop can deploy directly:

```bash
# From the laptop
git clone https://github.com/user/config.git  # Read from GitHub mirror
cd config
nix run .#deploy -- .#homelab --force  # --force allows uncommitted changes
```

The laptop's SSH and signing keys are already trusted, so this works.

## Networking Architecture

A NixOS router replaces the Verizon consumer router, enabling full control over NAT, firewall, VLANs, and policy routing.

### Router Placement

The router runs as a VM on the homelab for now, and moves to its own computer when one is available. It is a separate flake host with its own role, and only its hardware file (disk, NIC MACs) knows which machine it is on. Until the move, a homelab reboot also interrupts the internet, and the hardware watchdog and dedicated management port below don't apply.

### Physical Topology

This is the target, with the router on its own computer. For now, the router VM on the homelab takes that place.

```
[Internet]
    │
    │ Fiber
    │
[Verizon ONT]
    │
    │ Ethernet (cloned Verizon router WAN MAC)
    │
[NixOS Router] ── 4-port fanless PC (Intel N100, Intel i226-V NICs)
    │
    ├─ wan  (port 1, to ONT)
    ├─ lan  (port 2, to switch → desktop, laptop)
    ├─ lab  (port 3, to homelab)
    └─ iot  (port 4, to IoT devices, or VLAN on managed switch)
```

**Alternative**: 2-port router + managed switch with VLANs (iot and work become VLAN tags instead of physical ports).

### Subnets

| Network | Subnet | Purpose | Firewall Policy |
|---------|--------|---------|-----------------|
| `lan` | `10.42.10.0/24` | Personal devices (laptop, phone, desktop) | Full access to lab and internet |
| `lab` | `10.42.20.0/24` | Homelab and guest devices | Full access to internet, limited access to lan |
| `iot` | `10.42.30.0/24` | Smart home, untrusted devices | Internet only, no access to lan or lab |
| `work` | `10.42.40.0/24` | Work laptop (isolated) | Internet only, excluded from policy routing |

**Why 10.42.x?**
- `192.168.1.0/24` collides with Verizon's default and most hotel/café networks
- Collisions break Tailscale access to home when roaming
- `10.42.x` is uncommon enough to avoid collisions

### Router Configuration

Built with standard NixOS modules:

```nix
# modules/roles/router.nix
{ config, lib, ... }: {
  config = lib.mkIf (config.my.role == "router") {
    boot.kernel.sysctl = {
      "net.ipv4.ip_forward" = 1;
      "net.ipv6.conf.all.forwarding" = 1;
    };

    networking.nat = {
      enable = true;
      externalInterface = "wan";
      internalInterfaces = [ "lan" "lab" "iot" "work" ];
    };

    networking.firewall = {
      enable = true;
      filterForward = true;  # Filter forwarded traffic, not just local
    };

    services.dnsmasq = {
      enable = true;
      settings = {
        domain = "lab";
        interface = [ "lan" "lab" "iot" "work" ];
        dhcp-range = [
          "lan,10.42.10.100,10.42.10.200,24h"
          "lab,10.42.20.100,10.42.20.200,24h"
          "iot,10.42.30.100,10.42.30.200,24h"
          "work,10.42.40.100,10.42.40.200,24h"
        ];
        dhcp-option = [
          "option:router,10.42.10.1"  # Gateway
          "option:dns-server,10.42.10.1"  # Router is DNS
        ];
      };
    };
  };
}
```

### MAC Cloning

Verizon assigns DHCP leases based on WAN MAC. The old router's MAC is cloned so the NixOS router gets a lease immediately:

```nix
my.hardware.nics.wan = "aa:bb:cc:dd:ee:ff";  # Verizon router's WAN MAC

# Shared module renames interface
systemd.network.links."10-wan".linkConfig.MACAddressPolicy = "none";
systemd.network.links."10-wan".linkConfig.MACAddress = config.my.hardware.nics.wan;
```

**Assumption**: Internet-only service. Fios TV boxes (if present) would need the Verizon router kept in the path.

### Outbound Policy Routing

Certain domains exit via the edge box (Oregon or Canada), so those sites see a non-Virginia IP:

```
[laptop] → "example.com" → [router] → [WireGuard tunnel] → [edge box] → Internet
```

**Implementation**:
1. dnsmasq resolves selected domains and adds their IPs to an nftables set
2. New outbound connections to those IPs are marked with a firewall mark
3. Policy routing table sends marked packets over the WireGuard interface
4. DNS for those domains also goes over the tunnel (split-horizon DNS)

**Alternative**: Use Headscale/Tailscale app connector (built-in policy routing by domain).

### Split DNS

Internal services (Forgejo, Jellyfin, Grafana) resolve to LAN IPs when queried from inside, public IPs when queried from outside:

```nix
# dnsmasq config
services.dnsmasq.settings = {
  address = [
    "/git.lab/10.42.20.10"      # Forgejo resolves to homelab's LAN IP
    "/jellyfin.lab/10.42.20.10"
  ];
};
```

External clients (via Tailscale or public DNS) resolve to the public IP or Tailscale IP.

### Traffic Paths

#### Inbound Public Traffic

```
Internet → home public IP:443 → router:443 → Caddy (homelab) → service container
```

1. DNS points `jellyfin.example.com` to home public IP (Route 53 dynamic DNS)
2. Router forwards port 443 to Caddy on homelab
3. Caddy terminates TLS (Let's Encrypt via Route 53 DNS challenge)
4. Caddy reverse-proxies to the service (e.g., Jellyfin on port 8096)

#### Inbound via Cloudflare Tunnel (Temporary)

```
Internet → Cloudflare → cloudflared (homelab) → Caddy → service
```

Allows removing Cloudflare later without changing service configs (Caddy stays the single ingress point).

#### Internal Traffic

```
Laptop → service.lab → dnsmasq (router) → 10.42.20.10:443 (Caddy) → service
```

Split DNS resolves to LAN IP, bypassing the public internet.

#### Tailscale-Only Services

Some services listen only on `tailscale0`:

```nix
services.grafana.settings.server = {
  http_addr = "100.64.0.10";  # Tailscale IP only
  http_port = 3000;
};
```

Not reachable from LAN or internet, only from Tailscale.

### Safety Features

1. **Dedicated management port**: One interface (e.g., port 4) never gets firewall rules, always allows SSH
2. **Tailscale SSH**: Router is on the tailnet, accessible even if firewall is broken
3. **Hardware watchdog**: Reboots router if it hangs
4. **Magic rollback**: Auto-reverts failed deploys (see [Update Flow](#update-flow))

### Testing

nixosTest validates router config before deployment:

```nix
# flake-parts/checks.nix
{
  checks.router-test = nixosTest {
    name = "router";
    nodes = {
      router = { ... }: {
        imports = [ ./modules/hosts/router ];
      };
      client = { ... }: {
        virtualisation.vlans = [ 1 ];  # On LAN VLAN
      };
    };
    testScript = ''
      router.wait_for_unit("network.target")
      client.wait_for_unit("network.target")
      client.wait_until_succeeds("ping -c1 10.42.10.1")  # Router gateway
      client.wait_until_succeeds("ping -c1 1.1.1.1")     # Internet via NAT
      client.succeed("nslookup example.com")             # DNS works
    '';
  };
}
```

Run with `nix flake check` or `nix build .#checks.x86_64-linux.router-test`.

## Service Isolation

Services on the homelab run in containers or microVMs depending on trust and exposure.

### Isolation Levels

| Type | Use Case | Isolation | Examples |
|------|----------|-----------|----------|
| **NixOS container** | Trusted, internal services | Process isolation, shared kernel | Monitoring, DNS, Home Assistant, Jellyfin |
| **microVM** (microvm.nix) | Public-facing or untrusted apps | Full VM, separate kernel | Portfolio backend, public APIs |
| **Full VM** | Non-Linux or PCI passthrough | Complete isolation, UEFI/BIOS | Windows, router (until it has its own computer) |
| **OCI container** | Unpackaged apps | Process isolation, image-based | Prebuilt Docker images |

### NixOS Containers

Lightweight, share the kernel:

```nix
containers.jellyfin = {
  autoStart = true;
  privateNetwork = true;
  hostAddress = "10.42.20.1";
  localAddress = "10.42.20.11";

  config = { config, pkgs, ... }: {
    services.jellyfin.enable = true;
    services.jellyfin.openFirewall = true;

    # GPU transcoding
    hardware.opengl.enable = true;
    users.users.jellyfin.extraGroups = [ "render" "video" ];
  };

  bindMounts."/media" = {
    hostPath = "/srv/media";
    isReadOnly = false;
  };
};
```

Caddy route:

```nix
services.caddy.virtualHosts."jellyfin.example.com".extraConfig = ''
  reverse_proxy 10.42.20.11:8096
'';
```

### MicroVMs

Full VMs with their own kernel, using [microvm.nix](https://github.com/astro/microvm.nix):

```nix
# Portfolio backend as a separate nixosConfiguration
nixosConfigurations.portfolio = nixpkgs.lib.nixosSystem {
  system = "x86_64-linux";
  modules = [
    microvm.nixosModules.microvm
    {
      microvm = {
        hypervisor = "qemu";  # or "firecracker" for even lighter
        vcpu = 2;
        mem = 1024;
        shares = [{ source = "/srv/state/portfolio"; mountPoint = "/state"; }];
      };

      services.portfolio-backend.enable = true;

      # Has its own Headscale tag
      services.headscale.client.tags = [ "tag:portfolio" ];
    }
  ];
};
```

Start on homelab:

```nix
# On homelab host
systemd.services.microvm-portfolio = {
  wantedBy = [ "multi-user.target" ];
  script = "${nixosConfigurations.portfolio.config.system.build.toplevel}/bin/run-microvm";
};
```

**Why microVM over container for public apps?**
- Separate kernel: a kernel exploit in the app doesn't break the host
- Portable: can `scp` the microVM to EC2 and run unchanged
- Own Headscale identity: ACLs can restrict it independently

### Homelab Apps Module

A shared module generates services from a simple manifest:

```nix
# modules/features/homelab-apps.nix
{ config, lib, ... }:
let
  mkApp = name: opts: {
    # Generate container or microVM based on opts.isolation
    # Generate Caddy route from opts.domain → opts.port
    # Generate state directory /srv/state/${name}
  };
in {
  options.my.apps = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule {
      options = {
        src = lib.mkOption { type = lib.types.path; };  # Flake input
        cmd = lib.mkOption { type = lib.types.str; };
        port = lib.mkOption { type = lib.types.port; };
        domain = lib.mkOption { type = lib.types.str; };
        isolation = lib.mkOption { type = lib.types.enum [ "container" "microvm" ]; };
      };
    });
  };

  config = {
    # Generate containers, microVMs, Caddy routes from my.apps
  };
}
```

Usage:

```nix
my.apps.forgejo = {
  src = inputs.forgejo;  # Or just enable services.forgejo
  port = 3000;
  domain = "git.lab";
  isolation = "container";
};
```

## Storage Strategy

The homelab keeps the OS and all live data on its main disk. The 2TB HDD holds only backups, so one disk failing can't take both.

### Disk Layout

**Main disk (SSD)**:
- `/boot` - 512MB ESP
- `/` - ext4, OS and `/nix/store`
- `/srv` - btrfs, all live data:
  - `/srv/state` - container/service state (databases, configs)
  - `/srv/media` - Jellyfin media, large files
  - `/srv/cache` - attic cache, Steam LANCache
  - `/srv/repos` - Forgejo repos + LFS
  - `/srv/sync` - Shared folders
  - VM disk images

**HDD (2TB, btrfs)**:
- `/srv/backups` - Backups of the homelab's live data and of other machines

### Why Btrfs or ZFS?

**Btrfs**:
- Built into mainline kernel
- Snapshots: `btrfs subvolume snapshot /srv/media /srv/media-snapshot`
- Compression: `compress=zstd:3`
- RAID1 mirroring if a second HDD is added

**ZFS**:
- More mature, stronger data integrity
- Snapshots: `zfs snapshot pool/media@2024-01-01`
- Native encryption
- Requires `boot.supportedFilesystems = [ "zfs" ]` (not in mainline kernel)

**Decision**: Start with btrfs (simpler, mainline kernel), migrate to ZFS later if data integrity becomes critical.

### Snapshots

Automatic snapshots provide quick rollback:

```nix
services.btrbk = {
  instances.main = {
    onCalendar = "hourly";
    settings = {
      volume."/srv" = {
        snapshot_dir = ".snapshots";
        subvolume = {
          "media" = { snapshot_create = "always"; snapshot_preserve = "24h 7d 4w"; };
          "repos" = { snapshot_create = "always"; snapshot_preserve = "24h 7d 4w"; };
        };
      };
    };
  };
};
```

Keeps:
- Last 24 hourly snapshots
- Last 7 daily snapshots
- Last 4 weekly snapshots

### Mirror for Redundancy

Optional. Live data and its backup are already on different disks, so a mirror only saves restore time. To mirror the backup HDD with a second 2TB drive (~$50-60):

```bash
btrfs device add /dev/disk/by-id/ata-WDC_WD20EZRZ-... /srv/backups
btrfs balance start -dconvert=raid1 -mconvert=raid1 /srv/backups
```

### Health Monitoring

Run SMART checks on the HDD before deploying:

```bash
smartctl -a /dev/sda
```

Monitor in production:

```nix
services.smartd = {
  enable = true;
  notifications.mail.enable = true;  # Or ntfy
};
```

Alerts on:
- Reallocated sectors
- Temperature > 60°C
- Pending sectors

## Secrets Management

All secrets are encrypted with [agenix](https://github.com/ryantm/agenix) and decrypted at activation time.

### How Agenix Works

1. Each host has an SSH host key (`/etc/ssh/ssh_host_ed25519_key.pub`)
2. Secrets are encrypted to the public keys of hosts that need them
3. At activation, `agenix` decrypts secrets to `/run/agenix/<name>`
4. Services read from `/run/agenix/<name>` (a symlink)

### Adding a Secret

```bash
# In the repo
agenix -e forgejo-db-password.age

# Editor opens, enter the password, save

# Add to secrets/secrets.nix
let
  laptop = "ssh-ed25519 AAAAC3...";
  homelab = "ssh-ed25519 AAAAC3...";
in {
  "forgejo-db-password.age".publicKeys = [ homelab ];
}
```

Use in config:

```nix
age.secrets.forgejo-db-password = {
  file = ../../secrets/forgejo-db-password.age;
  owner = "forgejo";
  group = "forgejo";
  mode = "0400";
};

services.forgejo.database.passwordFile = config.age.secrets.forgejo-db-password.path;
```

### Provisioning Flow

When provisioning a new host:

1. `nixos-anywhere` installs the system, generates host keys
2. Provision script copies the host's public key
3. Script re-encrypts all secrets that the host needs
4. Script commits and pushes

### Secrets in the Repo

The `secrets/` directory contains `.age` files (encrypted) and `secrets.nix` (mapping secrets to hosts). Both are committed.

**Why it's safe**:
- `.age` files are encrypted with age (libsodium), secure even if the repo is public
- Private keys never enter the repo; they're generated on each host and stay there
- Decryption happens at activation time, not build time (so the Nix store doesn't hold plaintext secrets)

### Offline Backup

Keep offline (USB stick or paper):
- Age key for manual decryption (`~/.config/agenix/key.age`)
- Backup password
- 2FA recovery codes
- Headscale database encryption key

## Observability

Every host exports metrics and logs to the homelab. Alerts go to my phone via ntfy.

### Metrics

**Prometheus** scrapes every host:

```nix
# On every host
services.prometheus.exporters.node = {
  enable = true;
  enabledCollectors = [ "systemd" "processes" ];
  listenAddress = "100.64.0.X";  # Tailscale IP, not public
};

# On homelab
services.prometheus = {
  enable = true;
  scrapeConfigs = [
    { job_name = "laptop"; static_configs = [{ targets = [ "100.64.0.10:9100" ]; }]; }
    { job_name = "desktop"; static_configs = [{ targets = [ "100.64.0.11:9100" ]; }]; }
    { job_name = "homelab"; static_configs = [{ targets = [ "100.64.0.12:9100" ]; }]; }
    { job_name = "router"; static_configs = [{ targets = [ "100.64.0.13:9100" ]; }]; }
  ];
};
```

**Router-specific metrics**:
- Interface traffic (`node_network_receive_bytes_total`)
- WAN state (up/down)
- Connection counts (`node_nf_conntrack_entries`)
- DNS query stats (dnsmasq exporter)

### Logs

**Loki** collects logs from every host's journald:

```nix
# On every host
services.promtail = {
  enable = true;
  configuration = {
    server = { http_listen_port = 3031; };
    clients = [{ url = "https://loki.lab/loki/api/v1/push"; }];
    scrape_configs = [{
      job_name = "journal";
      journal = { max_age = "12h"; labels = { job = "systemd-journal"; host = config.networking.hostName; }; };
      relabel_configs = [{
        source_labels = [ "__journal__systemd_unit" ];
        target_label = "unit";
      }];
    }];
  };
};
```

Query in Grafana with LogQL:

```
{host="homelab"} |= "error"
{unit="forgejo.service"} | json | line_format "{{.msg}}"
```

### Dashboards

Grafana on homelab (Tailscale-only access):

- **Fleet Overview**: CPU, memory, disk, network per host
- **Commit Status**: Which commit each host runs, dirty flag, last update time
- **Router**: WAN traffic, connection tracking, DNS queries
- **Services**: Per-service uptime, request rates, error rates

### Alerts

**Alertmanager** routes to **ntfy**:

```nix
services.prometheus.alertmanager = {
  enable = true;
  configuration = {
    route = {
      receiver = "ntfy";
      group_by = [ "alertname" ];
      group_wait = "30s";
    };
    receivers = [{
      name = "ntfy";
      webhook_configs = [{
        url = "https://ntfy.lab/alerts";
        send_resolved = true;
      }];
    }];
  };
};
```

**Alert rules**:

```nix
services.prometheus.rules = [
  ''
    groups:
      - name: system
        rules:
          - alert: WanDown
            expr: node_network_up{device="wan"} == 0
            for: 2m
            annotations:
              summary: "WAN interface is down"

          - alert: DiskFull
            expr: (node_filesystem_avail_bytes / node_filesystem_size_bytes) < 0.15
            for: 5m
            annotations:
              summary: "Disk usage > 85% on {{ $labels.instance }}"

          - alert: ServiceFailed
            expr: node_systemd_unit_state{state="failed"} == 1
            for: 1m
            annotations:
              summary: "Systemd unit {{ $labels.name }} failed on {{ $labels.instance }}"
  ''
];
```

### External Monitoring

**Uptime Kuma** on the edge box monitors from outside:

- Home public IP reachable
- `jellyfin.example.com` returns 200
- Headscale reachable

If the home internet is down, edge box still alerts (via AWS SES or ntfy over public internet).

### Dead-Man Switches

Services that should run periodically ping a check URL when they succeed:

```nix
systemd.services.backup.script = ''
  # ... run backup
  curl https://uptime-kuma.lab/api/push/abc123
'';
```

Uptime Kuma expects a ping every 24 hours. Missing ping → alert.

### Alert Hygiene

**Delete alerts that never need action**. An alert should trigger a response:
- WAN down → check router, call ISP
- Disk full → delete old files, expand storage
- Service failed → check logs, restart service

If an alert fires and you ignore it, delete the alert. Alert fatigue kills observability.

## Conclusion

This architecture balances **simplicity** (off-the-shelf tools, minimal custom code) with **control** (NixOS everywhere, declarative config, full network ownership). It's designed to be **stable** (monthly updates, tested deploys, rollbacks) while remaining **flexible** (features toggle on/off, roles provide baselines, hardware is abstracted).

The seven design principles aren't aspirational; they're constraints that every change is evaluated against. When a feature doesn't fit the principles, the feature is rejected, not the principles.

For detailed operational procedures, see the guides in `docs/`.
