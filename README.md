# Centralized NixOS Infrastructure

> One git repo to describe every machine I own. Five machines become one project.

This repository contains the complete configuration for my entire personal computing infrastructure: laptop, desktop, homelab server, router, and cloud edge box. Every machine converges to this single source of truth, creating a self-maintaining fleet that requires about 1-2 hours of maintenance per month.

## What This Replaces

- Hand-configured machines with snowflake configs
- Proxmox virtualization layer
- Consumer ISP router (Verizon Fios)
- Eventually: Cloudflare as the only public entry point

## Why

**Simplified operations**: Five separate machines managed as one unified project with consistent tooling and update mechanisms.

**Rapid recovery**: A dead machine comes back in under an hour. The entire configuration is declarative and reproducible.

**Real-world learning**: Learn systems administration, cloud infrastructure, and networking by running production services, not toy examples.

**Not a platform for its own sake**: Every component must earn its place. Off-the-shelf tools win over custom glue code.

## Quick Start

```bash
# Clone the repository
git clone <repository-url>
cd config/src          # the flake lives in src/

# Enter development environment (includes all tools)
nix develop

# Check that everything evaluates
nix flake check --no-build

# Build the laptop
nix build .#nixosConfigurations.Dustin-Vivobook-Nix.config.system.build.toplevel --no-link
```

To bring a machine up for the first time, see [docs/startup-guide.md](docs/startup-guide.md).

## Hosts

Host names are the flake attributes in `src/flake-parts/machines.nix`.

| Host name | Hardware | Role | Status |
|-----------|----------|------|--------|
| `Vivobook` (`networking.hostName = "Dustin-Vivobook-Nix"`) | ASUS Vivobook | `laptop-station` | Partially deployed — drifted, see below |

The fleet table below is the long-term plan; only the Vivobook exists in the repo so far.

### Known Drift on the Vivobook

The running laptop is **not** a clean install of this flake. It was originally bootstrapped from a
separate, older repo (`configs/bootstrap-config`, the "CatP" flake), and this repo has not yet taken
over the whole machine:

- **System-level config** (hostname, boot loader, niri/catppuccin features) matches what this repo
  declares for the `Vivobook` host, so at least some `nixos-rebuild switch` against this flake has
  likely run.
- **Home-manager / dotfiles do not match this repo.** This flake declares a `home-manager` input in
  `flake.nix` but nothing in `src/` actually imports or wires it up — no role or feature sets
  `home-manager.users.omniladder`. It currently manages zero dotfiles.
- The dotfiles actually active on disk (`.zshrc`, `.zshenv`, `.p10k.zsh`, `.Xresources`, the running
  `eww-daemon` widget system) are leftovers from the old bootstrap-config's home-manager setup
  (`CatP/modules/dev/zsh.nix`, `CatP/modules/dev/tmux.nix`, `CatP/home/omniladder/load_eww.nix`).
  `.p10k.zsh` on disk is byte-identical to the one in `bootstrap-config`. **eww is not declared
  anywhere in this repo** but `eww-daemon.service` is running.
- Practical effect: running `nixos-rebuild switch --flake .#Vivobook` today will **not** remove or
  replace these leftovers, because this repo doesn't claim that territory yet. Don't assume the
  machine matches `ARCHITECTURE.md`/`CLAUDE.md` just because a switch succeeded.

**To close the gap**: wire `home-manager.nixosModules.home-manager` into the `laptop-station` role
and give `omniladder` an explicit home-manager config here (even an empty one), so a future switch
actually takes ownership of `~` and clears out the bootstrap-era state instead of ignoring it.

## The Fleet

| Host | Role | Main Features | Update Method |
|------|------|---------------|---------------|
| **laptop** | workstation | Admin controls, development, niri desktop | Pulls from Forgejo over Tailscale on boot/resume |
| **desktop** | workstation | Development, gaming (Steam), Windows VM | Pushed by CI, woken with WoL |
| **homelab** | server | Forgejo, CI, cache, Headscale, Caddy, monitoring | Updates itself on a timer |
| **router** | router | NAT, firewall, dnsmasq, VLANs, WoL relay | Manual approval with magic rollback |
| **edge** | edge | ARM EC2 instance, exit node, uptime monitoring | Pushed by CI |
| **installer** | installer | USB/network boot image with SSH access | Built when needed |

## Design Principles

Seven rules that guide every decision in this infrastructure:

1. **Everything is declared** - No manual configuration on machines
2. **One source of truth** - This repository is the only source of changes
3. **Smallest platform that works** - Prefer existing tools over custom code
4. **Stable by default** - NixOS stable channel, monthly updates, biannual upgrades
5. **Breakage is cheap** - CI builds everything first, rollbacks are easy
6. **Config uses names I control** - Hardware identified by MAC/ID, not kernel names
7. **Config and state are separate** - Config in git, state in `/srv/state` and backups

## Repository Structure

```
.
├── flake.nix              # Flake inputs and imports
├── keys.nix               # Deploy and signing public keys
├── flake-parts/           # Dev shell, formatter, checks (flake-parts modules)
├── hosts/                 # Hardware facts per machine
├── roles/                 # Entrypoint per machine (workstation, server, ...)
├── modules/               # Shared system-level setup (users, etc.)
├── cloud/                 # OpenTofu (Terraform) for AWS resources
├── secrets/               # agenix-encrypted secrets
└── docs/                  # Documentation (you are here)
```

Uses [flake-parts](https://flake.parts/) for the flake's outputs. Imports are listed explicitly in `flake.nix`. The layout above is the plan. Implemented parts are listed in `src/README.md`.

## Key Features

### Single Source of Truth

- **Forgejo** on the homelab serves as the fleet's authority
- **CI pipeline** builds every host, runs tests, and deploys automatically
- **GitHub** is a read-only mirror and off-site backup
- Every machine requires signed builds from authorized keys only

### Declarative Hardware

Hardware facts (disk IDs, NIC MACs) are stored as variables per host. Shared modules convert these to `disko` partitioning and interface renames, making configurations portable.

### Network Infrastructure

A NixOS router replaces the ISP's consumer router:
- **Subnets**: lan, lab, iot, work (isolated VLANs)
- **Outbound policy routing**: Selected domains exit via edge box
- **Safety**: Dedicated management interface, hardware watchdog
- **Testing**: nixosTests verify routing before deployment

### Security Model

- **Secrets**: agenix encrypts to host keys, allows public repo
- **Laptop**: Full-disk encryption, YubiKey SSH key
- **Homelab**: Admin access over Tailscale only, 2FA on Forgejo
- **Headscale**: ACL-based access control, key expiry enabled
- **Public exposure**: Only ports 80/443 forwarded, CrowdSec protection

### Observability

- **Metrics**: Prometheus + Grafana dashboards for all hosts
- **Logs**: Centralized with Loki
- **Alerts**: ntfy push notifications for failures
- **External monitoring**: Uptime Kuma on edge box
- **Commit tracking**: Dashboard shows which commit each machine runs

## Documentation

- [Architecture](ARCHITECTURE.md) - Deep dive into design decisions and structure
- [Getting Started](docs/getting-started.md) - Initial setup and prerequisites
- [Startup Guide](docs/startup-guide.md) - Bringing a machine up: hardware scan, secrets, VM test, install
- [Provisioning](docs/provisioning.md) - Adding a new machine to the fleet
- [Deployment](docs/deployment.md) - How updates flow from commit to production
- [Networking](docs/networking.md) - Router setup and network configuration
- [Security](docs/security.md) - Secrets, keys, and the security model
- [Monitoring](docs/monitoring.md) - Observability and alerting setup
- [Troubleshooting](docs/troubleshooting.md) - Common issues and recovery procedures
- [Development](docs/development.md) - Contributing and testing changes

## Roadmap

### Core Phases (Required)

0. **Setup** - Repository structure, flake-parts, import-tree, dev shell
1. **Laptop** - Workstation role, home-manager, niri desktop migration
2. **Homelab** - Migrate from Proxmox to NixOS, container services
3. **CI/CD** - Forgejo, deploy-rs, cache, signing, automated updates
4. **Router** - Replace Verizon router, VLANs, policy routing
5. **Security** - agenix secrets, Headscale ACLs, hardening

**Stability gate**: Run the core system unchanged for one month.

### Optional Upgrades (After Gate)

6. **Desktop** - Gaming setup, Windows VM with GPU passthrough
7. **Edge** - AWS deployment with OpenTofu
8. **Advanced monitoring** - Full observability stack
9. **Backup** - Automated backups to S3/B2
10. **Power** - UPS, JetKVM for out-of-band access

## Maintenance

Once built, the fleet is designed for minimal maintenance:

- **Monthly** (~10 min): Merge automated flake.lock update PR after CI passes
- **Twice yearly** (~one evening): Upgrade to next NixOS release
- **Between updates**: Nothing changes unless explicitly modified

## Open Questions

See [TODO.md](TODO.md) for current open questions and decisions to be made.

## License

This is a personal infrastructure repository. Feel free to use it as reference or inspiration for your own setup, but note that it's highly specific to my hardware and requirements.

## Acknowledgments

- [joshpearce/nix-router](https://github.com/joshpearce/nix-router) - Reference router configuration
- [nikitawootten/infra](https://github.com/nikitawootten/infra) - flake-parts + import-tree layout
- The NixOS community for comprehensive documentation and support
