# Provisioning Guide

This guide covers adding new machines to the fleet using nixos-anywhere and the hardware abstraction layer.

## Overview

Provisioning a new host involves:
1. Creating host configuration in git
2. Discovering hardware facts with nixos-facter
3. Installing NixOS remotely with nixos-anywhere
4. Adding to CI/CD pipeline
5. Verifying deployment

**Prerequisites**:
- Laptop configured and running from this repository (Phase 1 complete)
- Development environment (`nix develop`)
- Target machine reachable via SSH (or USB boot for initial access)
- Physical or remote access for troubleshooting

## Provisioning Workflow

### Step 1: Hardware Discovery

Boot the target machine with a NixOS installer or existing Linux system.

**Option A: Using nixos-facter** (recommended):

```bash
# On target machine (via SSH or physical access)
nix run github:numtide/nixos-facter -- -o facter.json

# Copy back to laptop
scp target-machine:facter.json ~/facter-<hostname>.json
```

nixos-facter outputs:
- CPU info
- Disk layout and IDs
- NIC MACs and names
- Memory
- System type (UEFI/BIOS)

**Option B: Manual discovery**:

```bash
# On target machine
lsblk -o NAME,SIZE,TYPE,SERIAL
ls -l /dev/disk/by-id/

ip link show

cat /sys/class/dmi/id/product_name
```

Note disk IDs and NIC MACs manually.

### Step 2: Create Host Configuration

Create `modules/hosts/<hostname>/default.nix`:

```nix
{ ... }: {
  # Choose the role
  my.role = "workstation";  # Or: server, router, edge, installer

  # Declare hardware facts (from facter.json or manual discovery)
  my.hardware = {
    disk = "/dev/disk/by-id/nvme-Samsung_SSD_980_1TB_S64ANJ0TA123456";
    nics.lan = "aa:bb:cc:dd:ee:ff";  # Primary NIC MAC
    # For routers, add additional NICs:
    # nics.wan = "bb:cc:dd:ee:ff:00";
  };

  # Enable features as needed
  my.dev.enable = true;
  my.gaming.enable = false;

  # Host-specific configuration
  networking.hostName = "<hostname>";
  system.stateVersion = "25.05";

  # UEFI or BIOS
  boot.loader.systemd-boot.enable = true;  # UEFI
  boot.loader.efi.canTouchEfiVariables = true;

  # Import facter hardware if available
  imports = [ ./facter.nix ];
}
```

If using nixos-facter, convert `facter.json` to `facter.nix`:

```bash
# Generate facter.nix from facter.json
nix run github:numtide/nixos-facter/to-nix -- facter-<hostname>.json > modules/hosts/<hostname>/facter.nix
```

`facter.nix` will provide:
- `nixpkgs.hostPlatform`
- `boot.initrd.availableKernelModules`
- `boot.kernelModules`
- Filesystems (to be replaced by disko)

### Step 3: Register in Flake

Add to `modules/flake/nixos.nix`:

```nix
// modules/flake/nixos.nix
{
  flake.nixosConfigurations = {
    laptop = /* ... */;
    homelab = /* ... */;

    # Add new host
    <hostname> = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        ./modules
        ./modules/hosts/<hostname>
      ];
    };
  };
}
```

**Build test**:

```bash
nix build .#nixosConfigurations.<hostname>.config.system.build.toplevel
```

Should succeed. If not, fix errors before proceeding.

### Step 4: Generate Host SSH Key

The host needs an SSH key for:
- agenix secret decryption
- deploy-rs deployment target

**Generate locally** (will be installed during nixos-anywhere):

```bash
ssh-keygen -t ed25519 -f ~/.ssh/<hostname>_host_ed25519_key -C "root@<hostname>" -N ""

# Public key
cat ~/.ssh/<hostname>_host_ed25519_key.pub
```

**Add to secrets mapping**:

```nix
// secrets/secrets.nix
let
  laptop = "ssh-ed25519 AAAAC3...";
  homelab = "ssh-ed25519 AAAAC3...";
  newhost = "ssh-ed25519 AAAAC3...";  // From above
in {
  # Existing secrets
  "forgejo-db-password.age".publicKeys = [ homelab ];

  # Add new host to relevant secrets
  "headscale-client.age".publicKeys = [ laptop homelab newhost ];
  // etc.
}
```

**Re-encrypt secrets**:

```bash
agenix -r
git add secrets/
git commit -m "feat(<hostname>): add host SSH key to secrets"
```

### Step 5: Prepare disko Configuration

The shared disko module (in `modules/features/disko.nix`) uses `my.hardware.disk` to partition.

**Default layout** (single-disk UEFI):
- ESP: 512MB, FAT32, `/boot`
- Root: Remaining space, ext4, `/`

If you need a different layout, customize in the host config:

```nix
// modules/hosts/<hostname>/default.nix
{
  disko.devices.disk.main = {
    device = config.my.hardware.disk;
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        esp = {
          size = "512M";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
          };
        };
        luks = {
          size = "100%";
          content = {
            type = "luks";
            name = "cryptroot";
            settings.allowDiscards = true;
            content = {
              type = "filesystem";
              format = "ext4";
              mountpoint = "/";
            };
          };
        };
      };
    };
  };
}
```

This example adds LUKS encryption (for laptop).

### Step 6: Install with nixos-anywhere

nixos-anywhere installs NixOS remotely over SSH.

**On your laptop**:

```bash
nix run github:nix-community/nixos-anywhere -- \
  --flake .#<hostname> \
  --build-on-remote \
  root@<target-ip>
```

**Flags**:
- `--flake .#<hostname>`: Use this flake's <hostname> configuration
- `--build-on-remote`: Build on target (faster if target has more resources)
- `root@<target-ip>`: SSH target

**What happens**:
1. nixos-anywhere SSHs to the target
2. Partitions the disk according to disko config
3. Installs NixOS
4. Copies the SSH host key
5. Reboots

**Troubleshooting**:
- **SSH fails**: Ensure target is booted with SSH enabled (NixOS installer ISO or existing system)
- **Disk busy**: Unmount existing partitions first
- **Build fails**: Test the build locally first (`nix build .#nixosConfigurations.<hostname>.config.system.build.toplevel`)

### Step 7: Verify Installation

After reboot, SSH to the new host:

```bash
ssh root@<target-ip>

# Check NixOS version
nixos-version

# Check systemd status
systemctl status

# Check that secrets decrypt (if any)
ls -l /run/agenix/
```

Everything should be operational.

### Step 8: Add to Deploy Configuration

Create a deploy-rs profile in `modules/flake/deploy.nix` (or wherever deploy-rs is configured):

```nix
{
  deploy.nodes.<hostname> = {
    hostname = "<target-ip-or-hostname>";
    profiles.system = {
      user = "root";
      sshUser = "deploy";
      path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos
        inputs.self.nixosConfigurations.<hostname>;
    };
  };
}
```

**Test deployment**:

```bash
deploy .#<hostname>
```

Should deploy successfully.

### Step 9: Add to CI Pipeline

If using GitHub Actions:

```yaml
// .github/workflows/deploy.yml
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: DeterminateSystems/nix-installer-action@main
      - run: nix build .#nixosConfigurations.<hostname>.config.system.build.toplevel

  deploy-<hostname>:
    needs: build
    runs-on: ubuntu-latest
    steps:
      - run: nix run .#deploy -- .#<hostname>
```

If using Forgejo Actions, similar structure.

**Commit and push**:

```bash
git add modules/hosts/<hostname> modules/flake/nixos.nix modules/flake/deploy.nix
git commit -m "feat: add <hostname> to fleet"
git push
```

CI should build and deploy the new host.

## Host-Specific Provisioning

### Provisioning a Laptop

Laptop-specific considerations:
- **Encryption**: Use LUKS (see disko example above)
- **Power management**: Included in workstation role
- **WiFi**: Ensure firmware is included (usually auto-detected by facter)
- **YubiKey**: Set up after initial install (see [security.md](security.md))

**Update method**: Pull-based with comin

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

Pulls on boot, resume, and every 6 hours.

### Provisioning a Desktop

Desktop-specific considerations:
- **Gaming**: Enable `my.gaming.enable = true;`
- **GPU passthrough**: Requires IOMMU and specific BIOS settings
- **Wake-on-LAN**: Enable in BIOS, configure NIC

**Update method**: Push-based with WoL

CI wakes the desktop before deploying.

### Provisioning the Homelab

Homelab-specific considerations:
- **Storage**: Main disk (SSD) for OS and live data, 2TB HDD for backups only
- **Containers**: NixOS containers for services
- **Networking**: Static IP on `lab` subnet
- **Forgejo**: Source of truth, self-updates via timer

**Disk layout**:
- `/boot`: 512MB ESP
- `/`: Ext4 on SSD (OS and Nix store)
- `/srv`: Btrfs on SSD (state, media, repos, cache)
- `/srv/backups`: Btrfs on the 2TB HDD (backups only)

**Update method**: Timer-based

```nix
systemd.timers.system-update = {
  wantedBy = [ "timers.target" ];
  timerConfig = {
    OnCalendar = "hourly";
    Persistent = true;
  };
};
```

### Provisioning the Router

**WARNING**: This can break internet for your whole network. Test in a VM first.

Router-specific considerations:
- **Hardware**: VM on the homelab for now; later a 4-port fanless N100 or 2-port + managed switch. The steps below are for the separate computer; see TODO.md Phase 4 for the VM.
- **WAN MAC cloning**: Clone Verizon router's MAC
- **Safety**: Dedicated management port, hardware watchdog, Tailscale SSH
- **Testing**: Extensive VM testing before physical deployment

**VM testing**:

```bash
nixos-rebuild build-vm --flake .#router
./result/bin/run-router-vm
```

In another terminal, create a client VM and verify DHCP, NAT, and DNS.

**Physical deployment**:
1. Build and test in VM
2. Deploy to router hardware
3. **Don't connect to network yet**
4. Verify config via management port or Tailscale
5. Physically swap routers (unplug Verizon, plug NixOS router)
6. Test from a client device
7. If broken, swap back immediately

**Update method**: Manual approval with magic rollback

```bash
deploy .#router --magic-rollback --confirm-timeout 180
```

Must confirm within 3 minutes or auto-reverts.

### Provisioning the Edge Box

Edge-specific considerations:
- **Platform**: AWS EC2 t4g.nano (ARM)
- **Deployment**: OpenTofu + deploy-rs
- **Minimal**: Small footprint, only essentials

**Provision with OpenTofu**:

```bash
cd cloud/
nix run .#tofu-init
nix run .#tofu-apply
```

This creates:
- EC2 instance
- Security groups
- Elastic IP
- Route 53 DNS record

Then deploy NixOS:

```bash
deploy .#edge
```

## Decommissioning a Host

To remove a host from the fleet:

1. **Remove from CI/CD**: Delete from deploy configs and CI workflows
2. **Remove from monitoring**: Remove Prometheus scrape config
3. **Revoke secrets**: Remove host key from `secrets/secrets.nix`, re-encrypt
4. **Remove host config**: Delete `modules/hosts/<hostname>/`
5. **Remove from flake**: Delete from `modules/flake/nixos.nix`
6. **Commit**: `git commit -m "chore: decommission <hostname>"`

**Wipe the machine** (if repurposing or discarding):

```bash
# On the host
dd if=/dev/urandom of=/dev/sda bs=1M status=progress
```

Or use secure erase if supported by the drive.

## Troubleshooting Provisioning

### nixos-anywhere fails with "disk busy"

**Cause**: Existing partitions are mounted.

**Fix**:
```bash
# On target
umount -R /mnt
swapoff -a
cryptsetup close <luks-device>
```

Then retry nixos-anywhere.

### Build succeeds but host won't boot

**Cause**: Boot loader misconfiguration or hardware incompatibility.

**Fix**:
- Boot from installer USB
- Mount the system
- `nixos-enter`
- Check `/boot` contents
- Reinstall bootloader: `nixos-rebuild switch --install-bootloader`

### Secrets won't decrypt

**Cause**: Host SSH key not in `secrets/secrets.nix` or not installed correctly.

**Fix**:
- Verify host key is in `secrets/secrets.nix`
- Re-encrypt: `agenix -r`
- Redeploy

### Deploy works locally but CI deploy fails

**Cause**: SSH keys, network access, or signing keys differ between laptop and CI.

**Fix**:
- Ensure CI has deploy SSH key
- Ensure CI runner can reach the host
- Ensure builds are signed correctly

## Summary Checklist

Provisioning a new host:

- [ ] Boot target machine
- [ ] Run `nixos-facter`, copy output
- [ ] Create `modules/hosts/<hostname>/default.nix`
- [ ] Set `my.role`, `my.hardware`, features
- [ ] Add to `modules/flake/nixos.nix`
- [ ] Build test: `nix build .#nixosConfigurations.<hostname>.config.system.build.toplevel`
- [ ] Generate host SSH key
- [ ] Add key to `secrets/secrets.nix`, re-encrypt secrets
- [ ] Run `nixos-anywhere --flake .#<hostname> root@<target-ip>`
- [ ] SSH to host, verify functionality
- [ ] Add deploy-rs profile
- [ ] Test deploy: `deploy .#<hostname>`
- [ ] Add to CI pipeline
- [ ] Commit and push
- [ ] Monitor CI and deployment
- [ ] Add to monitoring (Prometheus scrape config)
- [ ] Verify updates work (comin, push, or timer depending on host)

Next reading: [deployment.md](deployment.md) for CI/CD setup.
