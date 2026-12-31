# Getting Started

This guide walks through initial setup, prerequisites, and your first interactions with the infrastructure repository.

## Prerequisites

### Required Knowledge

- **Nix fundamentals**: Understanding of derivations, flakes, and the Nix store
- **NixOS basics**: How NixOS configuration works, nixos-rebuild
- **Git**: Basic git operations (clone, commit, push)
- **Linux administration**: SSH, systemd, networking concepts
- **Command line**: Comfortable with bash and CLI tools

**If you're new to Nix**: Work through https://zero-to-nix.com/ first. This repository assumes Nix fluency.

### Required Tools

Install these on your local machine:

```bash
# Nix (with flakes enabled)
sh <(curl -L https://nixos.org/nix/install) --daemon
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf

# Git
# (Use your system package manager: apt, brew, etc.)
```

That's it. Everything else (deploy-rs, agenix, formatters, etc.) is in the dev shell.

## Initial Repository Setup

### 1. Clone the Repository

```bash
git clone <repository-url>
cd config
```

### 2. Enter Development Environment

```bash
nix develop
```

This drops you into a shell with all required tools:
- `deploy` - Deploy to hosts
- `agenix` - Manage secrets
- `nixfmt` - Format Nix code
- `tofu` - Terraform/OpenTofu for cloud resources
- All standard Nix tools

The dev shell is defined in `modules/flake/devshell.nix`.

### 3. Verify Everything Builds

```bash
nix flake check
```

This runs:
- Type checking for all modules
- Builds all host configurations
- Runs nixosTests
- Lints code

**Expected output**: All checks should pass. If anything fails, see [troubleshooting.md](troubleshooting.md).

### 4. Build a Specific Host

```bash
nix build .#nixosConfigurations.laptop.config.system.build.toplevel
```

This builds the laptop configuration and creates a `./result` symlink pointing to the system closure in the Nix store.

**Understanding the path**:
- `.#` - Current flake
- `nixosConfigurations` - Output defined in `modules/flake/nixos.nix`
- `laptop` - Hostname (from `modules/hosts/laptop/default.nix`)
- `.config.system.build.toplevel` - The full system closure

You can replace `laptop` with any host: `desktop`, `homelab`, `router`, `edge`, `installer`.

## Repository Structure Tour

```
.
├── flake.nix              # Flake inputs, delegates to flake-parts
├── flake.lock             # Locked dependency versions
├── keys.nix               # Deploy and signing public keys
├── modules/
│   ├── flake/            # Flake outputs (nixosConfigurations, devShells, etc.)
│   ├── roles/            # One role per host type
│   ├── features/         # Opt-in functionality
│   ├── home/             # Home-manager configs
│   └── hosts/            # Per-host configuration
├── cloud/                # OpenTofu for AWS resources
├── secrets/              # agenix-encrypted secrets
└── docs/                 # Documentation (you are here)
```

**Key concepts**:
- **flake-parts**: Splits flake.nix into modular pieces under `modules/flake/`
- **import-tree**: Auto-imports every `.nix` file, no manual import lists
- **Roles and features**: Each host has one role + optional features
- **Hardware abstraction**: Hardware facts as data, not hardcoded config

See [ARCHITECTURE.md](../ARCHITECTURE.md) for deep dive.

## Your First Change

Let's make a trivial change to verify the workflow.

### 1. Edit a Host Config

```bash
# Edit the laptop config
$EDITOR modules/hosts/laptop/default.nix
```

Add a comment:
```nix
{ ... }: {
  # My laptop configuration
  my.role = "workstation";
  # ... rest of config
}
```

### 2. Check That It Still Builds

```bash
nix build .#nixosConfigurations.laptop.config.system.build.toplevel
```

Should succeed with no changes (we only added a comment).

### 3. Format Your Code

```bash
nix fmt
```

This runs `nixfmt` on all `.nix` files. The formatter is defined in `modules/flake/formatter.nix`.

### 4. Commit Your Change

```bash
git add modules/hosts/laptop/default.nix
git commit -m "Add comment to laptop config"
```

**Don't push yet** - you haven't set up CI or deploy keys. This is just practice.

## Rekeying Secrets After a Fresh Install

A new install makes a new SSH host key. Secrets are encrypted to host keys, so the new machine
can't decrypt them until it's added to `secrets/secrets.nix` and the secrets are re-encrypted.
This is the "install first, rekey after" route. The startup guide (step 3) has the full detail.

1. Install normally. agenix will probably print a decryption error for that secret. The repo holds
   no login password, so set one before the first reboot or you can't log in:
   `nixos-enter --root /mnt -c 'passwd omniladder'`
2. On the new system, get the host key: `cat /etc/ssh/ssh_host_ed25519_key.pub`
3. Add that key to `secrets/secrets.nix` and run `agenix -r`. This must be done somewhere that has
   your personal private key. If the laptop is your only machine, restore `~/.ssh` from the backup
   onto it first.
4. Commit and run `nixos-rebuild switch`. The secrets now decrypt.

To avoid the rekey, back up `/etc/ssh/ssh_host_ed25519_key*` before wiping the disk and restore it
to `/mnt/etc/ssh/` during install. The host key then stays the same.

## Next Steps by Phase

Depending on which phase you're in (see [TODO.md](../TODO.md)):

### Phase 0: Setup (You Are Here)

You've just completed the "getting started" steps. Next:
- Read [ARCHITECTURE.md](../ARCHITECTURE.md) to understand design principles
- Read [development.md](development.md) to learn development workflows
- Proceed to Phase 1

### Phase 1: Laptop Configuration

Goal: Get your laptop running from this repository.

Next steps:
- Review `modules/hosts/laptop/default.nix`
- Configure hardware facts (disk, NICs)
- Test in a VM: `nixos-rebuild build-vm --flake .#laptop`
- Deploy: `sudo nixos-rebuild switch --flake .#laptop`

See [provisioning.md](provisioning.md) for detailed steps.

### Phase 2: Homelab Migration

Goal: Migrate from Proxmox to NixOS.

Prerequisites:
- Phase 1 complete (laptop is your admin machine)
- List of current Proxmox services (in TODO.md, open question 7)

Copying all data off Proxmox and testing a restore is the first step of this phase. Don't wipe the
machine before that. The phase also covers local backups to the 2TB HDD, Forgejo, the CI runner and
the Nix binary cache.

See [provisioning.md](provisioning.md) for homelab-specific steps.

### Phase 3: CI/CD Setup

Goal: Automate builds and deployments.

Prerequisites:
- Phases 1 and 2 complete
- Forgejo, the CI runner and the binary cache running on the homelab (Phase 2)

See [deployment.md](deployment.md) for CI setup.

### Phase 4: Router Deployment

Goal: Replace ISP router with NixOS router.

Prerequisites:
- Phases 1-3 complete
- A free network port on the homelab for WAN (the router runs there as a VM until it has its own computer)
- Physical access to network equipment

**Warning**: This can break internet for your whole network. Test thoroughly in VMs first.

See [networking.md](networking.md) for router setup.

## Common Questions

### Where do I start if I want to...

**...understand the overall architecture?**
→ Read [ARCHITECTURE.md](../ARCHITECTURE.md)

**...add a new feature to a host?**
→ See "Adding a New Feature" in [development.md](development.md)

**...provision a new machine?**
→ See [provisioning.md](provisioning.md)

**...understand how updates flow?**
→ See [deployment.md](deployment.md)

**...set up the router?**
→ See [networking.md](networking.md)

**...manage secrets?**
→ See [security.md](security.md)

**...debug a broken deployment?**
→ See [troubleshooting.md](troubleshooting.md)

**...contribute changes?**
→ See [development.md](development.md)

### Can I use this for my own infrastructure?

Yes, but this repository is highly specific to one person's hardware and requirements. You'd need to:

1. Fork the repository
2. Remove all host configurations
3. Change all secrets (obviously)
4. Add your own hardware
5. Adapt to your network topology
6. Modify to match your requirements

**Recommendation**: Use this as reference and inspiration, not as a template. The patterns (flake-parts, import-tree, roles + features) are portable. The specific configs are not.

### Do I need all five machines to use this?

No. The architecture supports any subset:
- **Just laptop**: Totally fine, use role = "workstation" and ignore the rest
- **Laptop + homelab**: Common starting point
- **Laptop + homelab + router**: Full home infrastructure

The edge box and desktop are optional additions.

### What if I don't have a homelab server?

You can run homelab services on your laptop or a Raspberry Pi. The "server" role is flexible. It just means "a machine that runs services," not necessarily dedicated hardware.

### Is this production-ready?

**It will be**. Right now it's in the build phase (see TODO.md phases). Once the stability gate passes (one month unchanged), it's production-ready.

Don't use this for business-critical systems. It's designed for personal infrastructure.

### How much does this cost to run?

**Hardware** (one-time):
- Router: ~$150-200 (4-port fanless N100 PC)
- Homelab: ~$300-600 (used mini PC or build your own)
- Optional: Second HDD to mirror the backups (~$50-60)

**Cloud services** (monthly):
- Edge box: ~$5/month (AWS t4g.nano)
- Backups: ~$1-7/month (S3 Deep Archive or Backblaze B2)
- DNS: ~$0.50/month (Route 53 hosted zone)
- **Total**: ~$7-13/month

**Your internet bill** doesn't change. You already have it.

**Your time**: 1-2 hours/month once stable.

### Can I run this without the cloud components?

Yes. The edge box is optional. Remove it and you lose:
- External monitoring (but you can use a free service like UptimeRobot)
- Exit node for policy routing (but you can use Tailscale exit nodes)
- Off-site presence (but you can use a VPS elsewhere)

Everything else runs on-premises.

## Help and Resources

### Documentation

- [ARCHITECTURE.md](../ARCHITECTURE.md) - Design decisions and deep dive
- [TODO.md](../TODO.md) - Roadmap, open questions, current phase
- [CLAUDE.md](../CLAUDE.md) - Guide for AI assistant sessions
- [README.md](../README.md) - Project overview

### External Resources

- [NixOS Manual](https://nixos.org/manual/nixos/stable/)
- [Home Manager Manual](https://nix-community.github.io/home-manager/)
- [Nix Pills](https://nixos.org/guides/nix-pills/) - Deep dive into Nix internals
- [Zero to Nix](https://zero-to-nix.com/) - Beginner-friendly tutorial
- [NixOS Wiki](https://nixos.wiki/) - Community documentation
- [Nix Package Search](https://search.nixos.org/) - Find packages and options

### Community

- [NixOS Discourse](https://discourse.nixos.org/)
- [r/NixOS](https://reddit.com/r/NixOS)
- `#nixos` on various IRC/Matrix/Discord servers

## Summary

You should now:
- Have the repository cloned
- Understand the basic structure
- Be able to enter the dev shell
- Build and check the flake
- Know where to go next based on your current phase

**Next reading**: [ARCHITECTURE.md](../ARCHITECTURE.md) for design principles, then [development.md](development.md) for workflows.
