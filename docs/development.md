# Development Guide

This guide covers development workflows, testing practices, and contribution guidelines for this infrastructure repository.

## Development Environment

### Entering the Dev Shell

```bash
cd /path/to/config
nix develop
```

This provides:
- `deploy` - deploy-rs for remote deployments
- `agenix` - Secret management
- `nixfmt` - Code formatter
- `tofu` - OpenTofu (Terraform) for cloud resources
- `nixd` or `nil` - Nix LSP for editor integration
- Standard Nix tools: `nix`, `nix-build`, `nix-shell`, etc.

All dependencies are pinned in `flake.lock`. No system-wide installation needed.

### Editor Setup

**VSCode/VSCodium**:
```json
{
  "nix.enableLanguageServer": true,
  "nix.serverPath": "nixd",
  "[nix]": {
    "editor.defaultFormatter": "brettm12345.nixfmt-vscode",
    "editor.formatOnSave": true
  }
}
```

**Neovim** (with lspconfig):
```lua
require('lspconfig').nixd.setup{}
-- Auto-format on save
vim.api.nvim_create_autocmd("BufWritePre", {
  pattern = "*.nix",
  callback = function()
    vim.lsp.buf.format()
  end,
})
```

**Helix** (built-in Nix support, just ensure nixd is in PATH via dev shell)

### Pre-Commit Hooks (Optional)

```bash
# In the repository
nix develop
git config core.hooksPath .githooks/

# Create .githooks/pre-commit
cat > .githooks/pre-commit <<'EOF'
#!/usr/bin/env bash
nix fmt --check || {
  echo "Code not formatted. Run 'nix fmt' to fix."
  exit 1
}
EOF
chmod +x .githooks/pre-commit
```

This blocks commits with unformatted code.

## Development Workflows

### Adding a New Feature

1. **Create the feature module**:

```bash
$EDITOR modules/features/my-feature.nix
```

```nix
{ config, lib, pkgs, ... }:
let
  cfg = config.my.my-feature;
in {
  options.my.my-feature = {
    enable = lib.mkEnableOption "my feature description";

    # Additional options
    setting = lib.mkOption {
      type = lib.types.str;
      default = "default value";
      description = "Description of this setting";
    };
  };

  config = lib.mkIf cfg.enable {
    # Implementation
    environment.systemPackages = with pkgs; [ package1 package2 ];
    services.example.enable = true;

    # Use cfg.setting in config
    services.example.config = cfg.setting;
  };
}
```

2. **Enable on a host**:

```bash
$EDITOR modules/hosts/laptop/default.nix
```

```nix
{ ... }: {
  my.role = "workstation";

  # Enable your new feature
  my.my-feature.enable = true;
  my.my-feature.setting = "custom value";
}
```

3. **Test the build**:

```bash
nix build .#nixosConfigurations.laptop.config.system.build.toplevel
```

4. **Format and commit**:

```bash
nix fmt
git add modules/features/my-feature.nix modules/hosts/laptop/default.nix
git commit -m "feat: add my-feature module"
```

### Modifying an Existing Feature

1. **Find the feature module**:

```bash
# Search for the feature
find modules/features -name "*keyword*.nix"

# Or grep for the option name
grep -r "my.feature-name" modules/
```

2. **Make your changes**:

```bash
$EDITOR modules/features/feature-name.nix
```

3. **Test on affected hosts**:

```bash
# Find which hosts use this feature
grep -r "my.feature-name.enable" modules/hosts/

# Build each affected host
nix build .#nixosConfigurations.laptop.config.system.build.toplevel
nix build .#nixosConfigurations.desktop.config.system.build.toplevel
```

4. **Run checks**:

```bash
nix flake check
```

5. **Commit**:

```bash
nix fmt
git add modules/features/feature-name.nix
git commit -m "fix: update feature-name to do X"
```

### Adding a New Host

See [provisioning.md](provisioning.md) for the complete host provisioning workflow.

Quick summary:
1. Create `modules/hosts/<hostname>/default.nix`
2. Add to `modules/flake/nixos.nix` in `nixosConfigurations`
3. Generate SSH host key
4. Add host key to `secrets/secrets.nix`
5. Build and test
6. Deploy

### Testing Changes

#### Level 1: Build Test

**Fastest**, catches syntax errors and type errors:

```bash
nix build .#nixosConfigurations.<host>.config.system.build.toplevel
```

**Do this**: On every change before committing.

#### Level 2: Flake Check

**Fast**, runs all checks and tests:

```bash
nix flake check
```

This runs:
- Module checks (options type checking)
- nixosTests (if any)
- Formatter check
- Builds all hosts

**Do this**: Before pushing.

#### Level 3: VM Test

**Moderate speed**, boots the config in a VM:

```bash
nixos-rebuild build-vm --flake .#<host>
./result/bin/run-*-vm
```

The VM:
- Boots the system in QEMU
- Has full services running
- Network is isolated (NAT by default)
- Disk is temporary (lost on exit)

**Do this**: For risky changes (new services, init system changes, boot config).

**Tip**: Press Ctrl+Alt+G to release mouse from VM.

#### Level 4: Deploy to Test Host

If you have a spare machine or can reprovision easily:

```bash
deploy .#test-host
```

**Do this**: For high-risk changes (router, bootloader, disk layout).

#### Level 5: Production with Rollback

Deploy to production, but with safety:

```bash
deploy .#<host> --magic-rollback --confirm-timeout 180
```

If you don't confirm within 180 seconds (3 minutes), the host auto-reverts.

**Do this**: For router deploys or when physical access is available.

### Writing Tests

Tests go in `modules/flake/checks.nix`.

**Example: Testing a service**:

```nix
{
  checks.my-service-test = nixosTest {
    name = "my-service";

    nodes = {
      server = { ... }: {
        imports = [ ./modules/features/my-service.nix ];
        my.my-service.enable = true;
      };

      client = { ... }: {
        # Minimal client config
      };
    };

    testScript = ''
      start_all()

      server.wait_for_unit("my-service.service")
      server.wait_for_open_port(8080)

      client.wait_for_unit("network.target")
      client.succeed("curl http://server:8080")
    '';
  };
}
```

**When to write tests**:
- New services with complex setup
- Critical infrastructure (router, DNS, DHCP)
- Multi-host interactions
- Regression prevention

**When NOT to write tests**:
- Trivial config changes
- Single-option toggles
- Host-specific tweaks

Run a specific test:
```bash
nix build .#checks.x86_64-linux.my-service-test
```

### Code Style

**Formatting**: Use `nix fmt` (runs nixfmt). No debates, just auto-format.

**Naming conventions**:
- Feature options: `my.<feature-name>.<option>`
- Hardware facts: `my.hardware.<fact>`
- Secrets: `age.secrets.<service-name>-<secret-name>`
- Containers: `containers.<service-name>`
- Systemd units: Follow standard naming (`my-service.service`)

**Comments**:
- Add comments for non-obvious logic
- Don't comment obvious things ("# Enable SSH" above `services.openssh.enable = true`)
- Use `# TODO:` for known issues to fix later

**Module structure** (consistent order):
```nix
{ config, lib, pkgs, ... }:
let
  cfg = config.my.feature;
in {
  options = { ... };

  imports = [ ... ];

  config = lib.mkIf cfg.enable {
    # Order: environment, users, services, systemd, networking, ...
  };
}
```

### Commit Messages

Follow conventional commits:

```
type(scope): short description

Longer explanation if needed.

Fixes #123
```

**Types**:
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation only
- `refactor`: Code refactor (no behavior change)
- `test`: Add or update tests
- `chore`: Maintenance (update flake.lock, etc.)

**Scopes** (optional):
- `laptop`, `desktop`, `homelab`, `router`, `edge`
- `ci`, `secrets`, `monitoring`
- `features/<feature-name>`

**Examples**:
```
feat(homelab): add Jellyfin service
fix(router): correct VLAN tagging for iot subnet
docs: update provisioning guide with facter usage
chore: update flake inputs (2024-11)
```

### Branching Strategy

**Simple approach** (for single developer):
- `main` branch only
- Commit directly to main
- CI validates before deploying

**If you want more safety**:
- Feature branches: `feat/feature-name`
- PR to `main`
- CI runs on PR, merges if passing
- Forgejo or GitHub can enforce this

For a personal project, main-only is fine. The CI is your safety net.

## Common Development Tasks

### Update Flake Inputs

**Monthly routine**:

```bash
nix flake update
git add flake.lock
git commit -m "chore: update flake inputs ($(date +%Y-%m))"
git push
# CI will build and deploy
```

**Update a single input**:

```bash
nix flake lock --update-input nixpkgs
```

**Add a new input**:

```nix
// flake.nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.05";
    home-manager.url = "github:nix-community/home-manager/release-25.05";

    # New input
    new-thing.url = "github:user/new-thing";
    new-thing.inputs.nixpkgs.follows = "nixpkgs";  // Use our nixpkgs
  };
}
```

Then use in a module:
```nix
{ inputs, ... }: {
  imports = [ inputs.new-thing.nixosModules.default ];
}
```

**Warning**: Stay under ~5-7 total inputs (excluding core). Every input is a maintenance burden.

### Add a Package Overlay

For packages not in nixpkgs or needing a different version:

```nix
// modules/features/overlays.nix
{ inputs, ... }: {
  nixpkgs.overlays = [
    (final: prev: {
      my-package = prev.my-package.overrideAttrs (old: {
        version = "1.2.3";
        src = final.fetchFromGitHub {
          owner = "user";
          repo = "repo";
          rev = "v1.2.3";
          sha256 = "...";
        };
      });
    })
  ];
}
```

Or for a completely new package:
```nix
my-custom-tool = final.stdenv.mkDerivation {
  pname = "my-custom-tool";
  version = "0.1.0";
  src = ./path/to/source;
  buildInputs = [ final.pkg1 final.pkg2 ];
  installPhase = ''
    mkdir -p $out/bin
    cp my-tool $out/bin/
  '';
};
```

### Debug a Build Failure

1. **Read the error carefully**. Nix errors are verbose but usually accurate.

2. **Check syntax**:
```bash
nix flake check
```

3. **Build specific host**:
```bash
nix build .#nixosConfigurations.<host>.config.system.build.toplevel --show-trace
```

`--show-trace` shows the full stack trace.

4. **Common errors**:
   - **Infinite recursion**: Circular dependency in config
   - **Attribute not found**: Typo in option name or missing import
   - **Type error**: Wrong type for an option (e.g., string instead of list)
   - **Missing option**: Accessing an option that doesn't exist (check `mkIf` conditions)

5. **Interactive debugging**:
```bash
nix repl
:lf .
:p nixosConfigurations.laptop.config.my.some-option
```

### Manage Secrets

**Add a new secret**:

```bash
agenix -e my-secret.age
# Editor opens, type the secret, save
```

**Add to secrets mapping**:

```nix
// secrets/secrets.nix
let
  laptop = "ssh-ed25519 AAAAC3...";
  homelab = "ssh-ed25519 AAAAC3...";
in {
  "my-secret.age".publicKeys = [ homelab laptop ];
}
```

**Use in a module**:

```nix
age.secrets.my-secret = {
  file = ../../secrets/my-secret.age;
  owner = "service-user";
  mode = "0400";
};

services.example.passwordFile = config.age.secrets.my-secret.path;
```

**Re-encrypt all secrets** (e.g., after adding a new host key):

```bash
agenix -r
```

**Edit an existing secret**:

```bash
agenix -e my-secret.age
```

### Deploy Changes

**Local deploy** (laptop only, emergency use):

```bash
sudo nixos-rebuild switch --flake .#laptop
```

**Remote deploy** (via deploy-rs):

```bash
deploy .#<host>
```

**Deploy with rollback safety**:

```bash
deploy .#router --magic-rollback --confirm-timeout 180
```

**Deploy all hosts**:

```bash
deploy
```

**In production**: Push to git, let CI deploy. Manual deploys are for testing and emergencies.

## Debugging and Troubleshooting

See [troubleshooting.md](troubleshooting.md) for detailed debugging procedures.

**Quick tips**:

- **Service won't start**: `journalctl -u <service> -f`
- **Build fails**: `nix build --show-trace`
- **Deploy fails**: Check SSH access, signing keys, and CI logs
- **Config doesn't apply**: Did you commit and push? Did CI run?
- **Secret won't decrypt**: Is the host key in `secrets/secrets.nix`?

## Performance Tips

**Reduce build times**:
- Use the binary cache (Attic on homelab or cachix)
- Don't build on resource-constrained machines (`max-jobs = 0`)
- Use `--fast` flag for deploy-rs during testing

**Reduce evaluation times**:
- Keep the number of modules reasonable (<100 files)
- Avoid complex `builtins` operations in hot paths
- Use `lib.mkDefault` sparingly

**Reduce flake lock time**:
- Lock to specific commits instead of branches for stable inputs
- Use `follows` to deduplicate nixpkgs across inputs

## Maintenance Checklist

**Weekly** (or as needed):
- [ ] Check CI for failed builds
- [ ] Review alerts (if any)
- [ ] Read logs for errors

**Monthly** (~10 minutes):
- [ ] Update flake.lock: `nix flake update`
- [ ] Verify CI passes
- [ ] Merge if green

**Twice yearly** (~one evening):
- [ ] Upgrade to next NixOS release (change nixpkgs URL in flake.nix)
- [ ] Test in VMs
- [ ] Deploy incrementally (laptop, desktop, homelab, router, edge)
- [ ] Monitor for issues

**Annually**:
- [ ] Review and clean up unused features
- [ ] Audit secrets (rotate if needed)
- [ ] Review firewall rules
- [ ] Check disk health (SMART)
- [ ] Test restores from backups

## Best Practices

1. **Test before deploying**: Always `nix flake check` before pushing
2. **Commit frequently**: Small commits are easier to debug
3. **Use descriptive commit messages**: Future you will thank you
4. **Document non-obvious choices**: Add comments for complex logic
5. **Keep features small and focused**: One feature = one cohesive concept
6. **Avoid premature abstraction**: Don't create a feature until it's needed on 2+ hosts
7. **Delete unused code**: Commented-out code goes in git history, not in files
8. **Review your changes**: Use `git diff` before committing
9. **Monitor after deploying**: Check metrics and logs after major changes

## Getting Help

**In order of preference**:

1. **Read the docs**: Start with [ARCHITECTURE.md](../ARCHITECTURE.md) and this guide
2. **Search the code**: `grep` and `find` are your friends
3. **Read NixOS manual**: https://nixos.org/manual/nixos/stable/
4. **Check NixOS options**: https://search.nixos.org/options
5. **Ask the community**: NixOS Discourse, Reddit, Discord, IRC

## Next Steps

- Read [deployment.md](deployment.md) to understand the CI/CD pipeline
- Read [provisioning.md](provisioning.md) to add new hosts
- Read [troubleshooting.md](troubleshooting.md) for debugging procedures
