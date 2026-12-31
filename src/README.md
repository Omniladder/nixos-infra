# NixOS Infrastructure Configuration

This directory contains the NixOS flake configuration for managing a personal computing fleet.

## Quick Start

### Enter the development environment:
```bash
nix develop
```

### Check the flake structure:
```bash
nix flake show
```

### Run all tests and checks:
```bash
nix flake check
```

### Format all Nix files:
```bash
nix fmt
```

### Update dependencies (monthly):
```bash
nix flake update
git add flake.lock
git commit -m "Update flake inputs ($(date +%Y-%m))"
```

## Directory Structure

```
.
├── flake.nix              # Flake inputs and imports
├── flake.lock             # Locked dependency versions
├── flake-parts/           # Flake-parts modules: devShells, formatter, checks
├── hosts/                 # Hardware facts per machine (see hosts/README.md)
├── roles/                 # Entrypoint per machine (see roles/README.md)
├── packaging/             # Tool bundles for one kind of work (see packaging/README.md)
├── modules/               # Shared system-level setup, e.g. users (see modules/README.md)
```

Each directory has a README explaining its purpose.

## Adding a Host

1. Put the machine's hardware facts in `hosts/`.
2. Create a role in `roles/` that imports the modules it needs.
3. Add the host to `flake-parts/machines.nix`, combining the hardware file, the role, and the hostname.

## Next Steps

1. **Configure secrets**:
   - Initialize agenix
   - Create `secrets/secrets.nix`
   - Add host SSH keys

## Flake Inputs

Current inputs (5 total - following the "smallest platform" principle):
- **nixpkgs**: `nixos-unstable` (HEAD and working tree). The laptop is a workstation, so unstable is allowed; critical hosts must stay on stable. See TODO.md Decision Log 2026-12-31.
- **flake-parts**: Flake organization framework
- **home-manager**: User environment management
- **agenix**: Secrets management
- **deploy-rs**: Deployment automation

## Testing

Test in a VM before deploying:
```bash
nixos-rebuild build-vm --flake .#<hostname>
./result/bin/run-<hostname>-vm
```

## Deployment

Via CI/CD (recommended):
```bash
git add .
git commit -m "Description of changes"
git push
# CI will build, test, and deploy
```

Manual deployment (emergency only):
```bash
nix run .#deploy -- .#<hostname> --force
```

## Documentation

See the parent directory for comprehensive documentation:
- `../ARCHITECTURE.md` - Technical design and principles
- `../README.md` - Project overview
- `../TODO.md` - Roadmap and current phase
- `../CLAUDE.md` - AI assistant guidance
- `../docs/` - Detailed guides
