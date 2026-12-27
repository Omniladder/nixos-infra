# Troubleshooting Guide

This guide covers common issues, debugging procedures, and recovery techniques for the infrastructure fleet.

## General Debugging Approach

1. **Identify the symptom**: What's broken? Service down? Build failing? Network issue?
2. **Check recent changes**: Did a recent deployment cause this?
3. **Review logs**: `journalctl`, Loki, CI logs
4. **Test incrementally**: Isolate the problem (VM test, single host, etc.)
5. **Rollback if needed**: Use boot menu or deploy-rs magic rollback
6. **Fix and redeploy**: Apply the fix, test, commit, push

## Build and Evaluation Issues

### Flake Check Fails

**Symptom**: `nix flake check` returns errors.

**Common causes**:
- Syntax error in a Nix file
- Type mismatch in options
- Missing import
- Infinite recursion

**Debug**:

```bash
nix flake check --show-trace
```

`--show-trace` shows full stack trace with file locations.

**Example error**:
```
error: attribute 'nonExistentOption' missing
at /path/to/module.nix:42:5
```

Fix: Check line 42 in module.nix, correct the option name.

### Host Won't Build

**Symptom**: `nix build .#nixosConfigurations.<host>.config.system.build.toplevel` fails.

**Debug**:

```bash
nix build .#nixosConfigurations.<host>.config.system.build.toplevel --show-trace
```

**Common errors**:

**1. "infinite recursion encountered"**:
- Circular dependency in config
- Often caused by `config` referencing itself incorrectly

**Fix**: Review recent changes, look for `config.my.option` used in defining `config.my.option`.

**2. "attribute 'X' missing"**:
- Typo in option name
- Option doesn't exist (check `nixos-option` or https://search.nixos.org)

**Fix**: Correct the option name or add the module that provides it.

**3. "value is a list while a set was expected"**:
- Type mismatch

**Fix**: Check option type in the module definition, adjust value.

**Interactive debugging**:

```bash
nix repl
:lf .
:p nixosConfigurations.laptop.config.services.example
```

Inspect config values interactively.

### Module Check Fails

**Symptom**: Error about option types or assertions.

**Example**:
```
error: The option `my.feature.setting` is used but not defined.
```

**Fix**: Either define the option or enable the module that provides it.

**Check option definition**:

```bash
nixos-option my.feature.setting
```

Or search: https://search.nixos.org/options?query=my.feature

## Deployment Issues

### Deploy Fails with SSH Error

**Symptom**: `deploy` or `nixos-rebuild` fails with "Permission denied" or "Connection refused".

**Debug**:

```bash
ssh deploy@<host>
# or
ssh root@<host>
```

If SSH fails, the issue is SSH access, not NixOS config.

**Common causes**:
- Deploy SSH key not authorized
- Host is down or unreachable
- Firewall blocks SSH
- Wrong username

**Fix**:

1. **Verify host is reachable**:
```bash
ping <host>
```

2. **Check SSH service on host** (via console or Tailscale):
```bash
systemctl status sshd
journalctl -u sshd -f
```

3. **Verify authorized keys**:
```bash
# On host
cat /home/deploy/.ssh/authorized_keys
# or
cat /root/.ssh/authorized_keys
```

Ensure your deploy key is listed.

4. **Verify firewall** (on host):
```bash
nix-shell -p nftables --run "nft list ruleset" | grep 22
```

Port 22 should be open.

### Deploy Fails with "signature verification failed"

**Symptom**: Host refuses to activate a build.

**Error**:
```
error: cannot add path '/nix/store/...' because it lacks a valid signature
```

**Cause**: Build is not signed by a trusted key.

**Fix**:

1. **Check trusted keys on host**:
```bash
# On host
nix show-config | grep trusted-public-keys
```

Should include signing keys from `keys.nix`.

2. **Sign the build**:
```bash
# On build machine (laptop or CI)
nix store sign --key-file /path/to/signing-key <path>
```

3. **Push signed build to cache**:
```bash
nix copy --to https://cache.lab <path>
```

4. **Redeploy**.

### Activation Fails

**Symptom**: Build succeeds, deploy pushes, but activation fails.

**Debug**:

```bash
# On host
journalctl -u nixos-activation -f
```

**Common causes**:
- Service won't start (systemd unit failure)
- Syntax error in generated config file
- Missing dependency (e.g., secret file)

**Example**:
```
Failed to start example.service: Unit example.service is masked
```

**Fix**: Unmask the unit or check why it's masked.

```bash
systemctl unmask example.service
```

Or review the module generating the unit.

### Changes Don't Apply

**Symptom**: Deployed successfully, but changes not visible.

**Possible causes**:

1. **Wrong host**: Deployed to a different host than intended
2. **Not committed**: Changes are local but not committed/pushed
3. **CI didn't run**: Check CI status
4. **Host hasn't pulled/updated**: For pull-based hosts

**Debug**:

1. **Check commit hash on host**:
```bash
# On host
nixos-version --configuration-revision
```

Compare to expected commit.

2. **Check when last activated**:
```bash
systemctl status nixos-activation
```

3. **Force update** (if pull-based):
```bash
systemctl start comin
# or
systemctl start system-update
```

4. **Re-deploy** (if push-based):
```bash
deploy .#<host>
```

## Service Issues

### Service Won't Start

**Symptom**: `systemctl status <service>` shows "failed".

**Debug**:

```bash
journalctl -u <service> -f
```

**Common causes**:

1. **Missing dependency**: Service requires another service or file

**Fix**: Check dependencies:
```bash
systemctl list-dependencies <service>
```

2. **Bad config**: Syntax error in service's config file

**Fix**: Read logs for specific error, fix config file path.

3. **Permissions**: Service user can't access required files

**Fix**: Check file ownership and permissions:
```bash
ls -l /path/to/file
```

Adjust in NixOS config:
```nix
systemd.services.example.serviceConfig = {
  User = "example-user";
  Group = "example-group";
};

users.users.example-user.extraGroups = [ "required-group" ];
```

4. **Port conflict**: Another service is using the port

**Fix**: Check ports:
```bash
ss -tulpn | grep <port>
```

Change port or stop conflicting service.

### Service Crashes Repeatedly

**Symptom**: Service starts then immediately crashes, systemd restarts it in a loop.

**Debug**:

```bash
journalctl -u <service> --since "5 minutes ago"
```

Look for error messages just before crash.

**Common causes**:
- Missing environment variable
- Crash on invalid config
- Dependency unavailable (e.g., database not ready)

**Fix**:

Increase restart delay to avoid spam:
```nix
systemd.services.example.serviceConfig = {
  Restart = "on-failure";
  RestartSec = "30s";
};
```

Add dependency:
```nix
systemd.services.example = {
  after = [ "postgresql.service" ];
  requires = [ "postgresql.service" ];
};
```

## Secrets Issues

### Secret Won't Decrypt

**Symptom**: `ls /run/agenix/<secret>` shows file missing or permission denied.

**Debug**:

```bash
# On host
systemctl status agenix
journalctl -u agenix
```

**Common causes**:

1. **Host key not in secrets.nix**: Secret not encrypted to this host's key

**Fix**:
```bash
# On laptop
$EDITOR secrets/secrets.nix
# Add host key to secret's publicKeys list
agenix -r  # Re-encrypt
git commit -m "fix: add <host> to <secret>"
git push
# Redeploy
```

2. **Host SSH key changed**: Re-provisioned host with new key

**Fix**: Same as above, update `secrets/secrets.nix` with new key.

3. **Secret file missing**: `.age` file not in repo

**Fix**: Check `secrets/` directory, ensure file exists and is committed.

### Can't Edit Secret

**Symptom**: `agenix -e secret.age` fails.

**Error**:
```
error: no valid identity found
```

**Cause**: Your personal age key or SSH key not in the secret's public keys list.

**Fix**:

Add your key to `secrets/secrets.nix`:
```nix
let
  laptop = "ssh-ed25519 AAAAC3...";
  your-key = "ssh-ed25519 AAAAC3...";  # Your key
  homelab = "ssh-ed25519 AAAAC3...";
in {
  "secret.age".publicKeys = [ laptop homelab your-key ];
}
```

Re-encrypt:
```bash
agenix -r
```

Now you can edit:
```bash
agenix -e secret.age
```

## Networking Issues

### Router Breaks Internet

**Symptom**: After deploying to router, internet is down.

**Immediate fix**:

1. **Wait 3 minutes**: If deployed with `--magic-rollback`, it auto-reverts
2. **Reboot router**: Select previous generation from boot menu
3. **Swap routers**: Unplug NixOS router, plug in Verizon router temporarily

**Debug** (via management port or Tailscale):

```bash
# On router
ip link show  # Check interfaces
ip route show  # Check routing table
systemctl status dnsmasq
systemctl status networking
journalctl -u networking -f
```

**Common causes**:
- Incorrect interface naming (check `my.hardware.nics`)
- NAT not enabled (`networking.nat.enable = true;`)
- Firewall blocking everything (`networking.firewall.enable = true;` but no rules)
- DHCP not running (`services.dnsmasq.enable = true;`)

**Fix**:
Revert to previous config, fix in a VM, test thoroughly, redeploy.

### Can't Reach Service

**Symptom**: Service is running but not accessible from network.

**Debug**:

1. **Check service is listening**:
```bash
# On host
ss -tulpn | grep <port>
```

2. **Check firewall**:
```bash
# On host
nftables: nft list ruleset | grep <port>
# or iptables: iptables -L -n | grep <port>
```

3. **Check from localhost**:
```bash
curl http://localhost:<port>
```

If this works, it's a firewall or network issue.

4. **Check Caddy/reverse proxy** (if applicable):
```bash
journalctl -u caddy -f
curl -v https://service.example.com
```

**Fixes**:

Open firewall:
```nix
networking.firewall.allowedTCPPorts = [ <port> ];
```

Or use service's built-in option:
```nix
services.example.openFirewall = true;
```

Fix Caddy route:
```nix
services.caddy.virtualHosts."service.example.com".extraConfig = ''
  reverse_proxy localhost:<port>
'';
```

### DNS Not Resolving

**Symptom**: `nslookup example.com` fails or returns wrong IP.

**Debug**:

1. **Check DNS server**:
```bash
cat /etc/resolv.conf
```

Should point to router (10.42.10.1) or upstream DNS.

2. **Check dnsmasq** (on router):
```bash
# On router
systemctl status dnsmasq
journalctl -u dnsmasq -f
dig @localhost example.com
```

3. **Check split DNS config**:
```bash
# On router
cat /etc/dnsmasq.conf | grep address
```

**Fixes**:

Restart dnsmasq:
```bash
systemctl restart dnsmasq
```

Fix split DNS config:
```nix
services.dnsmasq.settings.address = [
  "/git.lab/10.42.20.10"
  "/jellyfin.lab/10.42.20.10"
];
```

## Boot and Hardware Issues

### Host Won't Boot

**Symptom**: Host hangs at boot, drops to emergency shell, or reboots continuously.

**Debug**:

1. **Select previous generation** from boot menu
2. **Check logs** (via console or after booting previous gen):
```bash
journalctl -b -1  # Previous boot
journalctl -p err  # All errors
```

**Common causes**:
- Missing kernel module
- Incorrect disk UUIDs (after repartitioning)
- Filesystem errors

**Fixes**:

Boot into previous generation, fix config, redeploy.

For filesystem errors:
```bash
# From installer or rescue USB
fsck /dev/disk/by-id/...
```

### Disk Full

**Symptom**: Services failing, can't write files, `/nix/store` is full.

**Immediate fix**:

```bash
# Clear old NixOS generations
nix-collect-garbage --delete-older-than 30d

# Or delete specific generations
nix-env --list-generations --profile /nix/var/nix/profiles/system
nix-env --delete-generations <generation-numbers> --profile /nix/var/nix/profiles/system

# Free space
nix-store --gc
```

**Long-term fix**:

Automatic cleanup is already on for the laptop, from `src/modules/maintenance.nix`:
- `nix.gc`: weekly, deletes generations older than 30 days
- `nix.optimise`: weekly, hard-links identical store files
- `boot.loader.grub.configurationLimit = 20`: caps the boot menu (GRUB, not systemd-boot)

To enable the same on another workstation, import `modules/maintenance.nix` in its role.

Or expand disk (if possible).

### Hardware Failure

**Symptom**: SMART errors, disk not detected, memory errors.

**Immediate response**:

1. **Check SMART status**:
```bash
smartctl -a /dev/sda
```

Look for reallocated sectors, pending sectors, errors.

2. **Backup immediately** if degraded.

3. **Replace hardware**.

4. **Restore from backup** or reprovision.

**For mirrored disks** (btrfs RAID1 or ZFS mirror):
```bash
# btrfs
btrfs device remove /dev/sdb /srv
# Replace drive
btrfs device add /dev/sdc /srv
btrfs balance start -dconvert=raid1 -mconvert=raid1 /srv

# ZFS
zpool replace tank /dev/sdb /dev/sdc
```

## Recovery Procedures

### Full System Recovery from Backup

**Scenario**: Host is completely dead, need to rebuild from scratch.

**Prerequisites**:
- This repository (git clone)
- Backups (S3 or B2)
- Replacement hardware (if needed)

**Procedure**:

1. **Provision new host** (see [provisioning.md](provisioning.md)):
```bash
nix run github:nix-community/nixos-anywhere -- \
  --flake .#<hostname> \
  root@<target-ip>
```

2. **Restore state from backup**:
```bash
# On host
rclone sync b2:bucket/hostname/state /srv/state
# or
rustic -r s3:bucket restore latest /srv/state
```

3. **Restart services**:
```bash
systemctl start <services>
```

4. **Verify functionality**.

**Time estimate**: 1-4 hours depending on backup size.

### Recovering from Lost Secrets

**Scenario**: `secrets/` directory is lost or corrupted.

**If you have an offline backup**:
- Restore from backup

**If you don't**:
- Secrets are lost, must regenerate
- Regenerate all passwords, API keys, etc.
- Re-encrypt with agenix
- Redeploy everywhere

**Prevention**: Keep offline backup of age key and critical secrets on USB stick or paper.

### Break-Glass: Laptop Deploy

**Scenario**: Forgejo is down, CI can't deploy, need to fix a critical issue.

**Procedure**:

```bash
# Clone from GitHub mirror
git clone https://github.com/user/config.git emergency-config
cd emergency-config

# Make fix
$EDITOR modules/hosts/<host>/default.nix
git commit -m "emergency: fix critical issue X"

# Deploy directly (bypasses CI)
nix run .#deploy -- .#<host> --force
```

Laptop's SSH and signing keys are already trusted.

**After emergency is resolved**:
- Push fix to Forgejo
- Let CI redeploy normally

## Debugging Tools

**On hosts**:
- `journalctl` - Systemd logs
- `systemctl` - Service management
- `nix-store --verify --check-contents` - Verify Nix store integrity
- `nixos-option` - Inspect NixOS options
- `tcpdump` - Network packet capture
- `strace` - Trace system calls
- `lsof` - List open files

**In repo**:
- `nix repl` - Interactively evaluate Nix expressions
- `nix flake show` - Show flake outputs
- `nix eval` - Evaluate specific expression
- `nix-tree` - Explore dependency tree
- `nix why-depends` - Why does X depend on Y?

**Centralized**:
- Grafana - Metrics dashboards
- Loki - Centralized logs
- Prometheus - Metrics queries
- Uptime Kuma - External monitoring

## Getting Help

1. **Search logs**: Most issues leave a trail in journalctl or Loki
2. **Search NixOS issues**: https://github.com/NixOS/nixpkgs/issues
3. **Check NixOS Discourse**: https://discourse.nixos.org/
4. **Ask in NixOS community**: IRC, Matrix, Discord, Reddit
5. **Read the manual**: https://nixos.org/manual/nixos/stable/

## Summary

Most issues fall into a few categories:
- Build/evaluation errors → Check syntax, types, imports
- Deployment errors → Check SSH, signing, activation logs
- Service errors → Check systemd unit logs, permissions, ports
- Secrets errors → Check host keys, encryption
- Network errors → Check firewall, routing, DNS

Always check logs first, rollback if needed, fix in isolation, test thoroughly, redeploy.
