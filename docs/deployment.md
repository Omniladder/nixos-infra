# Deployment Guide

This guide covers the CI/CD pipeline, update mechanisms, and deployment procedures for the infrastructure fleet.

## Deployment Overview

Changes flow from developer → git → CI → production automatically:

```
┌──────────┐    ┌─────────┐    ┌────────┐    ┌─────────┐    ┌────────────┐
│ Developer│───▶│ Forgejo │───▶│   CI   │───▶│  Build  │───▶│   Deploy   │
│  (edit)  │    │  (git)  │    │ (test) │    │ (sign)  │    │ (to fleet) │
└──────────┘    └─────────┘    └────────┘    └─────────┘    └────────────┘
```

### Key Principles

1. **Single source of truth**: Forgejo (or GitHub during initial build) is canonical
2. **CI validates before deploy**: All hosts build and pass checks before any deployment
3. **Signed builds only**: Hosts verify that builds come from trusted signing keys
4. **Per-host update strategies**: Laptop pulls, desktop pushes, router manual approval
5. **Rollback is cheap**: Every deployment can revert in seconds

## Update Methods by Host

| Host | Method | Trigger | Rollback |
|------|--------|---------|----------|
| **Laptop** | Pull (comin) | Boot, resume, 6h timer | Boot menu, select previous generation |
| **Desktop** | Push (deploy-rs + WoL) | CI after build | Boot menu, deploy-rs magic rollback |
| **Homelab** | Pull (timer) | Hourly | Boot menu, manual switch |
| **Router** | Push with approval (deploy-rs) | Manual trigger | Magic rollback (3min timeout) |
| **Edge** | Push (deploy-rs) | CI after build | Boot menu, deploy-rs magic rollback |

## CI/CD Pipeline

### Architecture

**Option A: GitHub Actions** (simpler, vendor-hosted):

```
Developer ──▶ Git push ──▶ GitHub ──▶ GitHub Actions ──▶ Deploy
                                        │
                                        ├─ Build all hosts
                                        ├─ Run checks
                                        ├─ Sign builds
                                        ├─ Push to cache
                                        └─ Deploy
```

**Option B: Forgejo + Forgejo Actions** (self-hosted, full control):

```
Developer ──▶ Git push ──▶ Forgejo (homelab) ──▶ Forgejo Actions ──▶ Deploy
                                                   │
                                                   ├─ Build all hosts
                                                   ├─ Run checks
                                                   ├─ Sign builds
                                                   ├─ Push to cache
                                                   └─ Deploy
```

**Recommendation**: Option B. Forgejo and its runner are set up in Phase 2, and the pipeline is built on them in Phase 3. GitHub stays the source of truth until then.

### GitHub Actions Setup

**.github/workflows/ci.yml**:

```yaml
name: CI

on:
  push:
    branches: [ main ]
  pull_request:
    branches: [ main ]

jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: DeterminateSystems/nix-installer-action@main
        with:
          extra-conf: |
            experimental-features = nix-command flakes
      - uses: DeterminateSystems/magic-nix-cache-action@main

      - name: Check flake
        run: nix flake check

      - name: Format check
        run: nix fmt -- --ci

  build:
    needs: check
    runs-on: ubuntu-latest
    strategy:
      matrix:
        host: [laptop, desktop, homelab, router, edge]
    steps:
      - uses: actions/checkout@v4
      - uses: DeterminateSystems/nix-installer-action@main
      - uses: DeterminateSystems/magic-nix-cache-action@main

      - name: Build ${{ matrix.host }}
        run: |
          nix build .#nixosConfigurations.${{ matrix.host }}.config.system.build.toplevel

      - name: Generate SBOM
        run: |
          nix run nixpkgs#sbomnix -- ./result -o sbom-${{ matrix.host }}.json

      - name: Scan SBOM
        run: |
          nix run nixpkgs#vulnix -- sbom-${{ matrix.host }}.json || true

      - name: Upload SBOM
        uses: actions/upload-artifact@v4
        with:
          name: sbom-${{ matrix.host }}
          path: sbom-${{ matrix.host }}.json

  deploy:
    needs: build
    runs-on: ubuntu-latest
    if: github.ref == 'refs/heads/main' && github.event_name == 'push'
    steps:
      - uses: actions/checkout@v4
      - uses: DeterminateSystems/nix-installer-action@main

      - name: Setup deploy SSH key
        run: |
          mkdir -p ~/.ssh
          echo "${{ secrets.DEPLOY_SSH_KEY }}" > ~/.ssh/deploy_key
          chmod 600 ~/.ssh/deploy_key
          ssh-add ~/.ssh/deploy_key

      - name: Deploy desktop
        run: nix run .#deploy -- .#desktop

      - name: Deploy edge
        run: nix run .#deploy -- .#edge
```

**.github/workflows/deploy-router.yml** (manual trigger):

```yaml
name: Deploy Router

on:
  workflow_dispatch:

jobs:
  deploy-router:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: DeterminateSystems/nix-installer-action@main

      - name: Deploy router with magic rollback
        run: |
          nix run .#deploy -- .#router \
            --magic-rollback \
            --confirm-timeout 180
```

Manually trigger from GitHub Actions UI.

### Forgejo Actions Setup

**Similar structure**, but `.forgejo/workflows/ci.yml`.

Forgejo Actions can run on the homelab itself:

```yaml
runs-on: homelab-runner
```

This allows:
- Wake-on-LAN for desktop from LAN
- Direct access to internal network
- No cloud costs

**Setup Forgejo runner**:

```nix
// modules/hosts/homelab/default.nix
{
  services.forgejo-runner = {
    enable = true;
    instances.default = {
      enable = true;
      url = "https://git.lab";
      token = config.age.secrets.forgejo-runner-token.path;
      labels = [ "nix:docker://nixos/nix:latest" ];
    };
  };
}
```

### Build Signing

Every build is signed with a trusted key.

**Generate signing key** (on homelab):

```bash
nix key generate-secret --key-name homelab > /var/lib/signing-key
chmod 600 /var/lib/signing-key

nix key convert-secret-to-public < /var/lib/signing-key
# Output: homelab:ABC123...
```

**Add to keys.nix**:

```nix
// keys.nix
{
  signing = {
    homelab = "homelab:ABC123...";
    laptop = "laptop:DEF456...";
  };
}
```

**Use in CI**:

```yaml
- name: Sign build
  run: |
    nix store sign \
      --key-file /run/agenix/cache-signing-key \
      ./result
```

**Hosts verify signatures**:

```nix
// Applied to all hosts
{
  nix.settings = {
    trusted-public-keys = with keys.signing; [ homelab laptop ];
    require-sigs = true;
  };
}
```

### Binary Cache

**Option A: Attic** (self-hosted, on homelab):

```nix
// modules/hosts/homelab/default.nix
{
  services.atticd = {
    enable = true;
    settings = {
      listen = "[::]:8080";
      storage = {
        type = "local";
        path = "/srv/cache/attic";
      };
    };
  };
}
```

**CI pushes to cache**:

```yaml
- name: Push to cache
  run: |
    nix run nixpkgs#attic -- login homelab https://cache.lab ${{ secrets.ATTIC_TOKEN }}
    nix run nixpkgs#attic -- push homelab:nixos ./result
```

**Hosts use cache**:

```nix
{
  nix.settings.substituters = [ "https://cache.lab" ];
}
```

**Option B: Cachix** (hosted, easier):

```nix
{
  nix.settings.substituters = [ "https://cachix.org/cache/my-cache" ];
}
```

CI pushes with Cachix action.

## Per-Host Deployment

### Laptop: Pull-Based

Laptop pulls from Forgejo over Tailscale using **comin**.

**Configuration**:

```nix
// modules/hosts/laptop/default.nix
{
  services.comin = {
    enable = true;
    remotes = [{
      name = "origin";
      url = "https://git.lab/config.git";
      branches.main.name = "main";
    }];
  };
}
```

**When it pulls**:
- On boot
- On resume from suspend
- Every 6 hours (fallback timer)

**Why pull**: Laptop roams (home, café, offline). Can't reliably receive pushes.

**Manual pull**:

```bash
systemctl start comin
```

### Desktop: Push-Based with WoL

CI wakes the desktop if asleep, then deploys.

**Wake-on-LAN setup**:

1. **Enable in BIOS**: Look for "Wake on LAN" or "Wake on PCIe"
2. **Enable in NixOS**:

```nix
// modules/hosts/desktop/default.nix
{
  networking.interfaces.lan.wakeOnLan.enable = true;
}
```

3. **CI wakes before deploy**:

```yaml
- name: Wake desktop
  run: nix run .#wake-desktop

- name: Wait for desktop
  run: |
    for i in {1..30}; do
      if ping -c1 desktop.lab; then exit 0; fi
      sleep 2
    done
    exit 1

- name: Deploy
  run: nix run .#deploy -- .#desktop
```

**wake-desktop package**:

```nix
// modules/flake/packages.nix
{
  packages.wake-desktop = pkgs.writeShellScriptBin "wake-desktop" ''
    ${pkgs.wol}/bin/wol -i 10.42.10.255 aa:bb:cc:dd:ee:ff
  '';
}
```

Replace `aa:bb:cc:dd:ee:ff` with desktop's NIC MAC.

### Homelab: Timer-Based

Can't use CI to deploy to the host running CI (circular dependency). Instead, homelab updates itself on a timer.

**Configuration**:

```nix
// modules/hosts/homelab/default.nix
{
  systemd.timers.system-update = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "hourly";
      Persistent = true;
    };
  };

  systemd.services.system-update = {
    serviceConfig.Type = "oneshot";
    path = with pkgs; [ git nixos-rebuild ];
    script = ''
      cd /srv/config
      git fetch origin
      git reset --hard origin/main
      nixos-rebuild switch --flake .#homelab
    '';
  };
}
```

**Why timer**: Avoids circular dependency. Homelab updates itself after CI validates.

**Manual update**:

```bash
systemctl start system-update
```

### Router: Manual Approval

Router changes can break internet. Requires manual trigger + magic rollback.

**CI workflow** (manual dispatch):

```yaml
on:
  workflow_dispatch:

jobs:
  deploy-router:
    steps:
      - run: |
          nix run .#deploy -- .#router \
            --magic-rollback \
            --confirm-timeout 180
```

**Procedure**:
1. Trigger "Deploy Router" workflow manually
2. Router applies new config
3. Test connectivity (ping, browse, Tailscale)
4. If working: SSH to router, run `deploy-rs confirm` within 3 minutes
5. If broken: Do nothing, auto-reverts after 3 minutes

**Why manual**: High-risk change. Human verification required.

### Edge: Standard Push

Standard deploy-rs push. Edge is always reachable (public IP + Tailscale).

**CI deploys automatically** after build passes.

## Rollback Procedures

### Rollback via Boot Menu

**On any host** (physical or remote console access):

1. Reboot the machine
2. At boot menu, select previous NixOS generation
3. Boot into previous config
4. System is now rolled back

**Make permanent**:

```bash
# From the previous generation
nix-env --rollback --profile /nix/var/nix/profiles/system
```

Or fix the config and redeploy.

### Rollback via deploy-rs Magic Rollback

**For router and edge** (remote hosts):

If deploy-rs is used with `--magic-rollback`, the host automatically reverts if you don't confirm success.

**Automatic**: Do nothing, wait 3 minutes, system reverts.

**Manual confirm** (if it worked):

```bash
ssh root@<host>
deploy-rs confirm
```

### Rollback via comin

**For laptop** (pull-based):

Laptop pulls from main branch. To rollback:

1. **Revert the commit**:

```bash
git revert HEAD
git push
```

2. **Force pull on laptop**:

```bash
systemctl start comin
```

Or reboot (pulls on boot).

### Emergency Rollback: Laptop Direct Deploy

If Forgejo is down and you need to deploy from laptop:

```bash
# Clone from GitHub mirror (read-only)
git clone https://github.com/user/config.git
cd config

# Make emergency fix
$EDITOR modules/hosts/<host>/default.nix
git commit -m "emergency: fix X"

# Deploy directly from laptop (bypasses CI)
nix run .#deploy -- .#<host> --force
```

Laptop's SSH and signing keys are trusted, so this works.

**Use only in emergencies**. Bypasses CI validation.

## Monitoring Deployments

### Commit Tracking

Every system records its commit:

```nix
{
  system.configurationRevision = inputs.self.rev or "dirty";
}
```

**View on a host**:

```bash
cat /run/current-system/nixos-version
# Or
nixos-version --configuration-revision
```

**Dashboard**: Grafana shows which commit each host runs (via node exporter).

### Deployment Metrics

Prometheus tracks:
- Last activation time (`node_systemd_unit_active_enter_timestamp_seconds`)
- Current NixOS generation (`node_systemd_unit_info`)
- Dirty builds (uncommitted changes)

**Alert if a host is behind**:

```promql
(time() - node_systemd_unit_active_enter_timestamp_seconds{name="nixos-activation.service"}) > 86400
```

Fires if host hasn't activated in 24 hours.

### Logs

**CI logs**: In GitHub Actions or Forgejo Actions UI

**Host logs**:
```bash
journalctl -u nixos-activation -f
```

**Centralized logs**: Loki collects from all hosts

```
{host="desktop"} |~ "activation"
```

## Testing Deployments

### 1. Local Build Test

```bash
nix build .#nixosConfigurations.<host>.config.system.build.toplevel
```

Catches:
- Syntax errors
- Type errors
- Missing imports

**Do this before every commit.**

### 2. Flake Check

```bash
nix flake check
```

Runs all checks, tests, and builds all hosts.

**Do this before pushing.**

### 3. Deploy to Test Host

If available:

```bash
deploy .#test-host
```

Verify functionality before deploying to production.

### 4. Dry-Run Deploy

```bash
deploy .#<host> --dry-activate
```

Builds and pushes but doesn't activate. Check what would change.

### 5. Staged Rollout

Deploy to hosts in order of risk:

1. Edge (low impact, external)
2. Desktop (low impact, easy recovery)
3. Homelab (moderate impact, auto-updates)
4. Laptop (moderate impact, you're using it)
5. Router (high impact, breaks everything if wrong)

## Troubleshooting Deployments

See [troubleshooting.md](troubleshooting.md) for detailed debugging.

**Common issues**:

**Deploy fails with "signature verification failed"**:
- Ensure builds are signed with a trusted key
- Check `nix.settings.trusted-public-keys` on the host

**Deploy fails with SSH error**:
- Verify SSH access: `ssh deploy@<host>`
- Check deploy SSH key is authorized

**Build succeeds but activation fails**:
- SSH to host: `journalctl -u nixos-activation -f`
- Check for service startup failures
- Rollback via boot menu if needed

**Host doesn't pick up changes**:
- Verify commit is pushed to Forgejo/GitHub
- Check CI ran and passed
- For pull-based: `systemctl start comin`
- For push-based: Re-trigger deploy

## Best Practices

1. **Always run checks before pushing**: `nix flake check`
2. **Test in VM for risky changes**: `nixos-rebuild build-vm`
3. **Monitor after deployment**: Check metrics and logs
4. **Use magic rollback for routers**: `--magic-rollback --confirm-timeout 180`
5. **Deploy incrementally**: Edge → Desktop → Homelab → Laptop → Router
6. **Keep CI fast**: Use binary cache, avoid unnecessary rebuilds
7. **Tag releases**: `git tag v1.0.0` for milestone commits
8. **Document breaking changes**: In commit message and TODO.md

## Summary

Deployments flow automatically from git through CI to the fleet. Each host uses the update method that matches its role and accessibility. Rollbacks are cheap and fast. CI validates before any production deployment.

**Next reading**: [monitoring.md](monitoring.md) for observability setup.
