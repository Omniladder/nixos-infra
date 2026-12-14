# ADR-003: Hardware Abstraction Layer

**Status**: Accepted

**Date**: 2026-11-12

## Context

NixOS configurations reference hardware directly:
```nix
boot.loader.grub.device = "/dev/sda";
networking.interfaces.ens3.useDHCP = true;
fileSystems."/".device = "/dev/disk/by-uuid/abc-123";
```

This creates problems:
- **Non-portable**: `/dev/sda` becomes `/dev/sdb` if you add a disk
- **Fragile**: `ens3` changes to `enp0s1` if hardware changes
- **Not declarative**: Hardware facts (MAC addresses, disk IDs) mixed with config logic

Machines need to be:
- **Reproducible**: Config should work if hardware is cloned
- **Resilient**: Survive disk reordering, NIC slot changes
- **Portable**: Move config to new hardware with minimal changes

## Decision

Treat hardware as **data**, not code. Hosts declare hardware facts via structured options, shared modules convert facts to configuration.

### Hardware Facts (Data)

Each host declares:
```nix
my.hardware = {
  disk = "/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_S64ANJ0TA123456";
  nics.lan = "aa:bb:cc:dd:ee:ff";
  nics.wan = "bb:cc:dd:ee:ff:00";  # Only for routers
};
```

### Shared Modules (Code)

Modules convert facts to NixOS config.

**Disk partitioning** (`modules/features/disko.nix`):
```nix
disko.devices.disk.main = {
  device = config.my.hardware.disk;
  content = {
    type = "gpt";
    partitions = {
      esp = { size = "512M"; type = "EF00"; /* ... */ };
      root = { size = "100%"; /* ... */ };
    };
  };
};
```

**Interface naming** (`modules/features/network-renames.nix`):
```nix
systemd.network.links = lib.mapAttrs' (name: mac:
  lib.nameValuePair "10-${name}" {
    matchConfig.MACAddress = mac;
    linkConfig.Name = name;
  }
) config.my.hardware.nics;
```

Result:
- Disk `nvme-Samsung_SSD_980_...` becomes primary disk (disko partitions it)
- NIC `aa:bb:cc:dd:ee:ff` becomes `lan` interface
- NIC `bb:cc:dd:ee:ff:00` becomes `wan` interface

### Hardware Discovery

Use **nixos-facter** to generate hardware facts:

```bash
# On target machine
nixos-facter -o facter.json

# Convert to Nix
nix run github:numtide/nixos-facter/to-nix -- facter.json > facter.nix
```

`facter.nix` imported in host config provides detected hardware facts.

## Options Considered

### Option A: Hardcoded Hardware

Directly reference hardware in config:

```nix
{
  boot.loader.grub.device = "/dev/sda";
  networking.interfaces.ens3.useDHCP = true;
  fileSystems."/".device = "/dev/disk/by-uuid/abc-123";
}
```

**Pros**:
- Simple, no abstraction
- Standard NixOS pattern

**Cons**:
- Breaks if hardware changes (disk reordered, NIC moved)
- Non-portable (can't reuse config on different hardware)
- Fragile (kernel changes interface naming)

**Verdict**: Rejected. Too fragile.

### Option B: Hardware as Parameters

Pass hardware facts as function parameters:

```nix
{ diskId, lanMac, ... }: {
  boot.loader.grub.device = diskId;
  # ...
}
```

**Pros**:
- Hardware separated from logic
- More portable

**Cons**:
- Parameters must be threaded through every module
- Verbose (every module needs to accept these params)
- Still requires manual translation (diskId → grub.device)

**Verdict**: Better than Option A, but still cumbersome.

### Option C: Hardware Abstraction Layer (chosen)

Hardware facts as structured data (`my.hardware`), shared modules convert to config.

**Pros**:
- Declarative (hardware is just data)
- Portable (change `my.hardware`, config adapts)
- Centralized conversion logic (one place handles disk → disko, MAC → interface name)
- Composable (multiple modules can use `my.hardware`)

**Cons**:
- Additional abstraction layer
- Must understand the abstraction to modify hardware config

**Verdict**: Best for portability and maintainability.

## Rationale

### Why separate hardware from config?

1. **Portability**: If you clone a machine, you only change `my.hardware`, not the entire config.

2. **Resilience**: Hardware changes (disk reordered, NIC moved) don't break config. Just update `my.hardware.disk` or `my.hardware.nics`.

3. **Clarity**: Hardware facts are clearly separated from configuration logic. Easy to see "this machine has this disk and this NIC."

### Why structured options?

1. **Type safety**: `my.hardware.disk` is type-checked (must be a string, ideally a path).

2. **Discoverability**: `nixos-option my.hardware` shows all hardware options.

3. **Validation**: Can add assertions (e.g., "disk must be /dev/disk/by-id/...").

### Why shared modules for conversion?

1. **DRY**: Every host needs disk partitioning and interface naming. Don't duplicate this logic.

2. **Consistency**: All hosts use the same partition layout (from disko module).

3. **Maintainability**: Change partition scheme once, applies to all hosts.

### Why nixos-facter?

1. **Automated discovery**: No manual `lsblk` and `ip link` commands.

2. **Comprehensive**: Detects CPU, memory, disks, NICs, boot mode (UEFI/BIOS).

3. **Standardized output**: Structured JSON, easy to parse.

4. **Maintained**: Part of nixos-anywhere ecosystem, actively maintained.

## Consequences

### Positive

- **Portable configs**: Move config to new hardware by changing `my.hardware` only
- **Resilient to hardware changes**: Disk reordering, NIC slot changes don't break config
- **Clear separation**: Hardware facts vs. configuration logic
- **Easy provisioning**: `nixos-facter` automates discovery
- **Consistent partitioning**: All hosts use the same disko layout

### Negative

- **Abstraction overhead**: Must understand `my.hardware` and how it's used
- **Indirection**: Can't directly see "which disk is used" in the host config (must check shared module)
- **Requires tooling**: Depends on nixos-facter and disko

### Mitigation

- **Documentation**: ARCHITECTURE.md and CLAUDE.md explain `my.hardware`
- **Conventional naming**: `my.hardware.disk`, `my.hardware.nics.lan` are self-explanatory
- **Comments in host configs**: Explain which hardware facts are set and why

## Examples

### Laptop with Encryption

```nix
{
  my.hardware = {
    disk = "/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_...";
    nics.wlan0 = "aa:bb:cc:dd:ee:ff";
  };

  # Shared disko module handles this
  # disko.devices.disk.main encrypts with LUKS
}
```

### Router with Multiple NICs

```nix
{
  my.hardware = {
    disk = "/dev/disk/by-id/nvme-128GB-...";
    nics.wan = "aa:bb:cc:dd:ee:ff";
    nics.lan = "bb:cc:dd:ee:ff:00";
    nics.lab = "cc:dd:ee:ff:00:11";
    nics.iot = "dd:ee:ff:00:11:22";
  };

  # Shared network-renames module creates systemd links
  # wan becomes "wan", lan becomes "lan", etc.
}
```

### Migrating to New Hardware

Old hardware:
```nix
my.hardware.disk = "/dev/disk/by-id/ata-OLD_DISK_...";
```

New hardware:
```nix
my.hardware.disk = "/dev/disk/by-id/nvme-NEW_DISK_...";
```

Everything else stays the same.

## Related Decisions

- ADR-002: Roles and Features (roles consume `my.hardware` for their baseline configs)
- Relies on nixos-facter (external tool) and disko (flake input)

## References

- [disko documentation](https://github.com/nix-community/disko)
- [nixos-facter](https://github.com/numtide/nixos-facter)
- [nixos-anywhere](https://github.com/nix-community/nixos-anywhere) (uses disko and nixos-facter)
- [systemd.network.links](https://www.freedesktop.org/software/systemd/man/systemd.link.html) - Interface renaming
