# Pattern: Service Option Helpers

**Category**: Abstraction

**Status**: Active

## Problem

Every homelab service repeats the same option boilerplate:
```nix
options.my.services.jellyfin = {
  enable = mkEnableOption "Jellyfin";
  port = mkOption { type = types.port; default = 8096; };
  domain = mkOption { type = types.str; };
  openFirewall = mkOption { type = types.bool; default = false; };
  # Homepage dashboard metadata
  homepage.name = mkOption { type = types.str; default = "Jellyfin"; };
  homepage.icon = mkOption { type = types.str; default = "jellyfin.png"; };
  homepage.group = mkOption { type = types.str; default = "Media"; };
};
```

With 10+ services, this is 200+ lines of duplicated option definitions.

## Pattern

Create a helper function `mkServiceOptionSet` that stamps out standard options for each service.

### The Helper

```nix
// modules/lib/mk-service-option-set.nix
{ lib, ... }:
with lib;

{
  # Generate standard options for a homelab service
  mkServiceOptionSet = {
    name,           # Service identifier (e.g., "jellyfin")
    defaultPort,    # Default port number
    description,    # Human-readable description
    defaultDomain ? "${name}.lab",
    defaultIcon ? "${name}.png",
    defaultGroup ? "Services",
  }: {
    enable = mkEnableOption description;

    port = mkOption {
      type = types.port;
      default = defaultPort;
      description = "Port for ${name}";
    };

    domain = mkOption {
      type = types.str;
      default = defaultDomain;
      description = "Domain for ${name}";
    };

    openFirewall = mkOption {
      type = types.bool;
      default = false;
      description = "Open firewall for ${name}";
    };

    # Homepage dashboard integration
    homepage = {
      name = mkOption {
        type = types.str;
        default = name;
        description = "Display name on Homepage dashboard";
      };

      icon = mkOption {
        type = types.str;
        default = defaultIcon;
        description = "Icon filename for Homepage";
      };

      group = mkOption {
        type = types.str;
        default = defaultGroup;
        description = "Dashboard group for ${name}";
      };

      description = mkOption {
        type = types.str;
        default = description;
        description = "Service description for Homepage";
      };
    };
  };
}
```

### Expose via Flake

```nix
// modules/flake/lib.nix
{ inputs, ... }: {
  flake.lib = {
    mkServiceOptionSet = import ../lib/mk-service-option-set.nix { inherit (inputs.nixpkgs) lib; };
  };
}
```

### Or via specialArgs

```nix
// modules/flake/nixos.nix
{ inputs, ... }: {
  flake.nixosConfigurations.homelab = inputs.nixpkgs.lib.nixosSystem {
    specialArgs = {
      inherit inputs;
      inherit (inputs.self.lib) mkServiceOptionSet;
    };
    modules = [ ./modules ];
  };
}
```

## Example

### Before (Repetitive)

```nix
// modules/services/jellyfin.nix
{ config, lib, pkgs, ... }:
let
  cfg = config.my.services.jellyfin;
in {
  options.my.services.jellyfin = {
    enable = lib.mkEnableOption "Jellyfin media server";
    port = lib.mkOption { type = lib.types.port; default = 8096; };
    domain = lib.mkOption { type = lib.types.str; default = "jellyfin.lab"; };
    openFirewall = lib.mkOption { type = lib.types.bool; default = false; };
    homepage.name = lib.mkOption { type = lib.types.str; default = "Jellyfin"; };
    homepage.icon = lib.mkOption { type = lib.types.str; default = "jellyfin.png"; };
    homepage.group = lib.mkOption { type = lib.types.str; default = "Media"; };
  };

  config = lib.mkIf cfg.enable {
    services.jellyfin.enable = true;
    services.jellyfin.port = cfg.port;
    # ...
  };
}
```

### After (Using Helper)

```nix
// modules/services/jellyfin.nix
{ config, lib, pkgs, mkServiceOptionSet, ... }:
let
  cfg = config.my.services.jellyfin;
in {
  options.my.services.jellyfin = mkServiceOptionSet {
    name = "jellyfin";
    defaultPort = 8096;
    description = "Jellyfin media server";
    defaultGroup = "Media";
  };

  config = lib.mkIf cfg.enable {
    services.jellyfin.enable = true;
    services.jellyfin.port = cfg.port;

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];

    # Caddy reverse proxy (automatic from domain + port)
    services.caddy.virtualHosts.${cfg.domain}.extraConfig = ''
      reverse_proxy localhost:${toString cfg.port}
    '';
  };
}
```

### Multiple Services

```nix
// modules/services/forgejo.nix
{
  options.my.services.forgejo = mkServiceOptionSet {
    name = "forgejo";
    defaultPort = 3000;
    description = "Forgejo git forge";
    defaultDomain = "git.lab";
    defaultIcon = "forgejo.png";
    defaultGroup = "Development";
  };
}

// modules/services/grafana.nix
{
  options.my.services.grafana = mkServiceOptionSet {
    name = "grafana";
    defaultPort = 3001;
    description = "Grafana dashboards";
    defaultGroup = "Monitoring";
  };
}
```

## Rules

### When to Use

✅ **Use mkServiceOptionSet for**:
- Homelab services exposed via web UI
- Services that get reverse-proxied (Caddy)
- Services that appear on Homepage dashboard
- Services with standard needs (port, domain, firewall)

❌ **Don't use for**:
- System services (no web UI): SSH, systemd timers, etc.
- Built-in NixOS services that don't need abstraction
- One-off services that won't repeat the pattern

### When to Build It

**Don't build the abstraction immediately.** Wait until:
1. You have 2-3 services with the same pattern
2. The pattern is stabilized (not changing every service)
3. You can see what's common vs. what's service-specific

**Build it after the pattern emerges, not before.**

### Extending the Helper

Add service-specific options outside the helper:

```nix
{
  options.my.services.jellyfin = mkServiceOptionSet {
    name = "jellyfin";
    defaultPort = 8096;
    description = "Jellyfin media server";
  } // {
    # Jellyfin-specific options
    enableHardwareTranscoding = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };

    mediaPath = lib.mkOption {
      type = lib.types.path;
      default = "/srv/media";
    };
  };
}
```

Or use `lib.recursiveUpdate`:

```nix
{
  options.my.services.jellyfin = lib.recursiveUpdate
    (mkServiceOptionSet { ... })
    {
      enableHardwareTranscoding = lib.mkOption { ... };
      mediaPath = lib.mkOption { ... };
    };
}
```

## Pitfalls

### Pitfall 1: Building It Too Early

```nix
// ❌ After 1 service, you build an abstraction
options.my.services.jellyfin = mkServiceOptionSet { ... };
// Then the second service needs different options
// Now you have a helper that doesn't fit
```

**Fix**: Wait for 2-3 services, let the pattern emerge.

### Pitfall 2: Over-Abstracting

```nix
// ❌ Trying to handle every possible case
mkServiceOptionSet = {
  name, port, domain,
  protocol ? "http",
  authType ? "none",
  containerType ? "nixos",
  backupSchedule ? "daily",
  monitoring ? true,
  ...  // 20 more options
}:
```

**Fix**: Start minimal, add only what 80% of services need. Let services handle their unique needs.

### Pitfall 3: Forgetting to Expose It

```nix
// ❌ Helper defined but not available in modules
// modules/lib/mk-service-option-set.nix exists
// But modules can't access it
```

**Fix**: Expose via `specialArgs` or `flake.lib`, or import directly.

### Pitfall 4: Not Using Standard Options

```nix
// ❌ Reinventing wheels
mkServiceOptionSet = {
  name, port,
  enableService ? true,  // ❌ Not using mkEnableOption
  thePort ? 8080,        // ❌ Not using types.port
}:
```

**Fix**: Use standard lib helpers:
- `mkEnableOption` for enable flags
- `types.port` for ports
- `types.str` for strings

## Example: Full Service Module

```nix
// modules/services/jellyfin.nix
{ config, lib, pkgs, mkServiceOptionSet, ... }:

let
  cfg = config.my.services.jellyfin;
in {
  options.my.services.jellyfin = lib.recursiveUpdate
    (mkServiceOptionSet {
      name = "jellyfin";
      defaultPort = 8096;
      description = "Jellyfin media server";
      defaultGroup = "Media";
    })
    {
      # Jellyfin-specific
      enableHardwareTranscoding = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable hardware transcoding (requires GPU)";
      };

      mediaPath = lib.mkOption {
        type = lib.types.path;
        default = "/srv/media";
        description = "Path to media files";
      };
    };

  config = lib.mkIf cfg.enable {
    # NixOS service
    services.jellyfin = {
      enable = true;
      openFirewall = cfg.openFirewall;
    };

    # Override default port
    systemd.services.jellyfin.environment.JELLYFIN_PublishedServerUrl = "https://${cfg.domain}";

    # GPU access (if transcoding enabled)
    users.users.jellyfin.extraGroups = lib.mkIf cfg.enableHardwareTranscoding [ "render" "video" ];

    # Reverse proxy
    services.caddy.virtualHosts.${cfg.domain}.extraConfig = ''
      reverse_proxy localhost:${toString cfg.port}
    '';

    # Bind mount media
    systemd.services.jellyfin.serviceConfig.BindPaths = [ cfg.mediaPath ];
  };
}
```

Usage in host config:

```nix
// modules/hosts/homelab/default.nix
{
  my.services.jellyfin = {
    enable = true;
    domain = "jellyfin.example.com";  # Override default
    enableHardwareTranscoding = true;
    mediaPath = "/srv/media/jellyfin";
  };
}
```

## Summary

**mkServiceOptionSet eliminates boilerplate** for homelab services with standard needs.

**Build it after the pattern emerges** (2-3 services), not before.

**Keep it minimal**: Only common options. Let services handle their unique needs.

**Expose it properly**: Via specialArgs, flake.lib, or direct import.

## Related

- [Pattern: Homepage Dashboard Generation](homepage-dashboard.md) - Uses the homepage.* options from this helper
- [ARCHITECTURE.md - Service Isolation](../../ARCHITECTURE.md#service-isolation) - Where these services run
