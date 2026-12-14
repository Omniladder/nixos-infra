# Pattern: Homepage Dashboard Generation

**Category**: Integration

**Status**: Active

## Problem

Homepage dashboard shows all homelab services, but maintaining `services.yaml` by hand is tedious and error-prone:

```yaml
# Manually maintained
- Media:
  - Jellyfin:
      href: https://jellyfin.lab
      icon: jellyfin.png
      description: Media server
  - ...

- Development:
  - Forgejo:
      href: https://git.lab
      icon: forgejo.png
  - ...
```

**Issues**:
- Enable a service → must manually add to Homepage
- Disable a service → must manually remove from Homepage
- Change port/domain → must update Homepage
- Duplicate information (domain, port already in Nix config)

## Pattern

Generate `services.yaml` automatically from Nix configuration. Each service module registers its Homepage tile metadata, and the Homepage module collects all enabled services.

### Service Registration

Each service uses `mkServiceOptionSet` (see [service-option-helpers.md](service-option-helpers.md)) which includes Homepage metadata:

```nix
// modules/services/jellyfin.nix
{ config, lib, mkServiceOptionSet, ... }:

let
  cfg = config.my.services.jellyfin;
in {
  options.my.services.jellyfin = mkServiceOptionSet {
    name = "jellyfin";
    defaultPort = 8096;
    description = "Jellyfin media server";
    defaultDomain = "jellyfin.lab";
    defaultIcon = "jellyfin.png";
    defaultGroup = "Media";
  };

  config = lib.mkIf cfg.enable {
    # Service implementation...
    services.jellyfin.enable = true;
  };
}
```

### Homepage Module

Collects all enabled services and generates `services.yaml`:

```nix
// modules/services/homepage.nix
{ config, lib, pkgs, ... }:

let
  cfg = config.my.homepage;

  # Collect all enabled services
  enabledServices = lib.filterAttrs
    (name: service: service.enable or false)
    config.my.services;

  # Group services by homepage.group
  groupedServices = lib.foldl
    (acc: name:
      let
        service = config.my.services.${name};
        group = service.homepage.group;
      in
        acc // {
          ${group} = (acc.${group} or []) ++ [{
            ${service.homepage.name} = {
              href = "https://${service.domain}";
              icon = service.homepage.icon;
              description = service.homepage.description or "";
              # Optional: ping, widget, etc.
              ping = "https://${service.domain}";
            };
          }];
        }
    )
    {}
    (builtins.attrNames enabledServices);

  # Generate YAML from grouped services
  servicesYaml = pkgs.writeText "services.yaml"
    (lib.generators.toYAML {} groupedServices);

in {
  options.my.homepage = {
    enable = lib.mkEnableOption "Homepage dashboard";

    port = lib.mkOption {
      type = lib.types.port;
      default = 3000;
    };

    domain = lib.mkOption {
      type = lib.types.str;
      default = "home.lab";
    };
  };

  config = lib.mkIf cfg.enable {
    # Run Homepage in container
    containers.homepage = {
      autoStart = true;
      privateNetwork = true;
      hostAddress = "10.42.20.1";
      localAddress = "10.42.20.100";

      bindMounts = {
        "/app/config/services.yaml" = {
          hostPath = "${servicesYaml}";
          isReadOnly = true;
        };
      };

      config = { pkgs, ... }: {
        services.homepage-dashboard = {
          enable = true;
          listenPort = cfg.port;
        };
      };
    };

    # Reverse proxy
    services.caddy.virtualHosts.${cfg.domain}.extraConfig = ''
      reverse_proxy 10.42.20.100:${toString cfg.port}
    '';
  };
}
```

### Usage

Enable services and Homepage:

```nix
// modules/hosts/homelab/default.nix
{
  # Enable services
  my.services.jellyfin.enable = true;
  my.services.forgejo = {
    enable = true;
    domain = "git.lab";  # Override default
  };
  my.services.grafana.enable = true;

  # Enable Homepage dashboard
  my.homepage.enable = true;
}
```

**Result**: Homepage automatically shows tiles for Jellyfin, Forgejo, and Grafana, grouped correctly.

## Example

### Before (Manual)

**services.yaml**:
```yaml
---
- Media:
  - Jellyfin:
      href: https://jellyfin.lab
      icon: jellyfin.png
      description: Media server
      ping: https://jellyfin.lab

- Development:
  - Forgejo:
      href: https://git.lab
      icon: forgejo.png
      description: Git forge
      ping: https://git.lab

- Monitoring:
  - Grafana:
      href: https://grafana.lab
      icon: grafana.png
      description: Dashboards
      ping: https://grafana.lab
```

**Problems**:
- Added Jellyfin? Must edit YAML
- Changed Forgejo domain? Must update YAML
- Removed Grafana? Must remove from YAML

### After (Generated)

**Nix config**:
```nix
{
  my.services.jellyfin.enable = true;
  my.services.forgejo.enable = true;
  my.services.grafana.enable = true;

  my.homepage.enable = true;
}
```

**Generated services.yaml** (automatic):
```yaml
---
Media:
  - Jellyfin:
      href: https://jellyfin.lab
      icon: jellyfin.png
      description: Jellyfin media server
      ping: https://jellyfin.lab

Development:
  - Forgejo:
      href: https://git.lab
      icon: forgejo.png
      description: Forgejo git forge
      ping: https://git.lab

Monitoring:
  - Grafana:
      href: https://grafana.lab
      icon: grafana.png
      description: Grafana dashboards
      ping: https://grafana.lab
```

**Benefits**:
- Enable service → tile appears
- Disable service → tile disappears
- Change domain → tile updates
- Single source of truth (Nix config)

## Rules

### When to Use

✅ **Use auto-generation for**:
- Homelab dashboards (Homepage, Heimdall, etc.)
- Service lists that mirror Nix config
- Any "index of services" that duplicates information

❌ **Don't use for**:
- Dashboards with custom layouts (hand-craft those)
- Services not defined in Nix (external services)
- One-off or temporary services

### Service Requirements

For auto-generation to work, services must:
1. Have `enable` option
2. Provide Homepage metadata:
   - `homepage.name`
   - `homepage.icon`
   - `homepage.group`
   - `homepage.description`
3. Have `domain` or `port` for generating href

**Use `mkServiceOptionSet`** to ensure consistency (see [service-option-helpers.md](service-option-helpers.md)).

### Extending Metadata

Add more Homepage features:

```nix
{
  options.my.services.jellyfin = mkServiceOptionSet {
    # Standard fields...
  } // {
    # Homepage-specific extensions
    homepage.widget = lib.mkOption {
      type = lib.types.attrs;
      default = {
        type = "jellyfin";
        url = "https://jellyfin.lab";
        key = "{{HOMEPAGE_VAR_JELLYFIN_KEY}}";
      };
    };

    homepage.ping = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
  };
}
```

Then in Homepage module:

```nix
{
  ${service.homepage.name} = {
    href = "https://${service.domain}";
    icon = service.homepage.icon;
    description = service.homepage.description;
    ping = lib.mkIf service.homepage.ping "https://${service.domain}";
    widget = service.homepage.widget or null;
  };
}
```

## Pitfalls

### Pitfall 1: Service Without Metadata

```nix
// ❌ Service missing homepage fields
{
  options.my.services.custom = {
    enable = lib.mkEnableOption "custom service";
    port = lib.mkOption { ... };
    # Missing homepage.name, homepage.icon, homepage.group
  };
}

# Homepage module tries to generate YAML
# ERROR: service.homepage is undefined
```

**Fix**: Use `mkServiceOptionSet` or add Homepage fields manually:

```nix
{
  options.my.services.custom = {
    enable = lib.mkEnableOption "custom service";
    homepage.name = lib.mkOption { default = "Custom"; ... };
    homepage.icon = lib.mkOption { default = "custom.png"; ... };
    homepage.group = lib.mkOption { default = "Services"; ... };
  };
}
```

### Pitfall 2: Hardcoded URLs

```nix
// ❌ Hardcoded URL in Homepage config
{
  ${service.homepage.name} = {
    href = "https://jellyfin.lab";  // Breaks if service.domain changes
  };
}
```

**Fix**: Generate from service config:

```nix
{
  ${service.homepage.name} = {
    href = "https://${service.domain}";  // ✅ Dynamic
  };
}
```

### Pitfall 3: Invalid YAML Generation

```nix
// ❌ Service name has special characters
homepage.name = "My-Service@Lab";  // Invalid YAML key

# Generated YAML is malformed
```

**Fix**: Sanitize names or use proper YAML escaping:

```nix
homepage.name = lib.mkOption {
  type = lib.types.str;
  default = name;
  # Could add validation here
  apply = str: lib.replaceStrings ["@" ":"] ["_" "_"] str;
};
```

### Pitfall 4: Forgetting to Restart Homepage

```nix
# Changed service domain
my.services.jellyfin.domain = "media.lab";  // Changed from jellyfin.lab

# Deployed, but Homepage still shows old URL
```

**Cause**: Homepage container doesn't auto-restart when bind-mounted file changes.

**Fix**: Add systemd path unit to watch for changes:

```nix
{
  systemd.paths.homepage-config-watch = {
    wantedBy = [ "multi-user.target" ];
    pathConfig.PathChanged = "${servicesYaml}";
  };

  systemd.services.homepage-config-reload = {
    serviceConfig.Type = "oneshot";
    script = ''
      systemctl restart container@homepage
    '';
  };
}
```

Or simpler: manually restart after config changes.

## Advanced: Widgets

Homepage supports widgets (live data from services). Add widget support:

```nix
// In mkServiceOptionSet or service module
{
  homepage.widget = lib.mkOption {
    type = lib.types.nullOr lib.types.attrs;
    default = null;
    description = "Homepage widget configuration";
  };
}

// In service definition
{
  my.services.jellyfin.homepage.widget = {
    type = "jellyfin";
    url = "https://jellyfin.lab";
    key = "{{HOMEPAGE_VAR_JELLYFIN_KEY}}";
    enableBlocks = true;
    enableNowPlaying = true;
  };
}

// In Homepage module
{
  ${service.homepage.name} = {
    href = "https://${service.domain}";
    icon = service.homepage.icon;
    description = service.homepage.description;
  } // lib.optionalAttrs (service.homepage.widget != null) {
    widget = service.homepage.widget;
  };
}
```

## Summary

**Auto-generate Homepage config** from Nix service declarations

**Each service registers** its Homepage metadata (name, icon, group, description)

**Homepage module collects** all enabled services and generates `services.yaml`

**Result**: Enable service → tile appears, disable → tile disappears

**Requires**: Services must provide Homepage metadata (use `mkServiceOptionSet`)

## Related

- [Pattern: Service Option Helpers](service-option-helpers.md) - mkServiceOptionSet provides Homepage metadata
- [ARCHITECTURE.md - Homelab Apps](../../ARCHITECTURE.md#homelab-apps-module) - Service module organization
