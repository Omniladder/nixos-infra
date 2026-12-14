# Pattern: keys.nix Single Source of Truth

**Category**: Convention

**Status**: Active

## Problem

Public SSH keys appear in multiple places:
- `secrets/secrets.nix` (for agenix encryption)
- `specialArgs` (for module access)
- `users.users.*.openssh.authorizedKeys` (for SSH access)
- Deploy configurations

Duplicating keys across files leads to:
- Desync when keys change
- Forgetting to update one location
- Unclear which key is canonical

## Pattern

**One file holds all public keys**: `keys.nix` at repository root.

Everything else imports from this file.

### The Keys File

```nix
// keys.nix
{
  # User keys (for agenix editing and SSH access)
  users = {
    dustin = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAbc123... dustin@laptop";
  };

  # Host keys (for agenix decryption)
  hosts = {
    laptop = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBdef456... root@laptop";
    desktop = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBghi789... root@desktop";
    homelab = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBjkl012... root@homelab";
    router = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBmno345... root@router";
    edge = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBpqr678... root@edge";
  };

  # Deploy keys (for remote deployment)
  deploy = {
    laptop = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBstu901... deploy@laptop";
    ci = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBvwx234... ci-runner";
  };

  # Build signing keys (for Nix store signatures)
  signing = {
    homelab = "homelab:ABC123...";
    laptop = "laptop:DEF456...";
  };
}
```

### Used in secrets/secrets.nix

```nix
// secrets/secrets.nix
let
  keys = import ../keys.nix;

  # Flatten for convenience
  allHosts = builtins.attrValues keys.hosts;
  allUsers = builtins.attrValues keys.users;
  adminMachines = [ keys.hosts.laptop keys.hosts.homelab ];

in {
  # Database passwords: only homelab needs
  "postgres-password.age".publicKeys = [ keys.hosts.homelab ] ++ allUsers;
  "forgejo-db-password.age".publicKeys = [ keys.hosts.homelab ] ++ allUsers;

  # Headscale: all hosts need (Tailscale coordination)
  "headscale-client.age".publicKeys = allHosts ++ allUsers;

  # Signing keys: only admin machines
  "cache-signing-key.age".publicKeys = adminMachines ++ allUsers;

  # API keys: edge box only
  "cloudflare-api-token.age".publicKeys = [ keys.hosts.edge ] ++ allUsers;
}
```

### Used in specialArgs

```nix
// modules/flake/nixos.nix
{ inputs, ... }: {
  flake.nixosConfigurations = let
    keys = import ../../keys.nix;
  in {
    laptop = inputs.nixpkgs.lib.nixosSystem {
      specialArgs = {
        inherit inputs keys;
        username = "dustin";
      };
      modules = [ ./modules ];
    };

    # Same for other hosts...
  };
}
```

### Used in Modules

```nix
// modules/roles/base.nix
{ keys, username, ... }: {
  # User SSH access
  users.users.${username}.openssh.authorizedKeys.keys = [
    keys.users.dustin
  ];

  # Deploy user (for remote builds/deploys)
  users.users.deploy = {
    isNormalUser = true;
    openssh.authorizedKeys.keys = builtins.attrValues keys.deploy;
  };

  # Trust build signing keys
  nix.settings = {
    trusted-public-keys = builtins.attrValues keys.signing;
    require-sigs = true;
  };
}
```

### Used in Deploy Configuration

```nix
// modules/flake/deploy.nix (if using deploy-rs)
{ inputs, ... }: {
  flake.deploy = let
    keys = import ../../keys.nix;
  in {
    sshUser = "deploy";
    user = "root";

    nodes = {
      homelab = {
        hostname = "homelab.lab";
        profiles.system = {
          path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos
            inputs.self.nixosConfigurations.homelab;
        };
      };
      # ... other hosts
    };
  };
}
```

## Example

### Adding a New Host

1. **Generate host key** (during provisioning):
```bash
# On new host or via nixos-anywhere
ssh-keygen -t ed25519 -f /etc/ssh/ssh_host_ed25519_key -N ""
cat /etc/ssh/ssh_host_ed25519_key.pub
```

2. **Add to keys.nix**:
```nix
// keys.nix
{
  hosts = {
    laptop = "ssh-ed25519 AAAAC3...";
    desktop = "ssh-ed25519 AAAAC3...";
    newhost = "ssh-ed25519 AAAAC3... root@newhost";  # ← Add here
  };
}
```

3. **Re-encrypt secrets** (agenix automatically uses updated keys.nix):
```bash
agenix -r
```

4. **Commit**:
```bash
git add keys.nix secrets/
git commit -m "feat(newhost): add host key and re-encrypt secrets"
```

Done. The key is now available everywhere.

### Revoking a Host

1. **Remove from keys.nix**:
```nix
{
  hosts = {
    laptop = "ssh-ed25519 AAAAC3...";
    # oldhost = "ssh-ed25519 AAAAC3...";  # ← Remove
  };
}
```

2. **Re-encrypt**:
```bash
agenix -r
```

3. **Commit and deploy** to other hosts.

The revoked host can no longer decrypt secrets.

### Rotating Your Personal Key

1. **Generate new key**:
```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_new
```

2. **Update keys.nix**:
```nix
{
  users = {
    dustin = "ssh-ed25519 AAAAC3... dustin@laptop";  # New key
  };
}
```

3. **Re-encrypt**:
```bash
# Using your old key (still works until you commit)
agenix -r

# Or temporarily add both keys to secrets.nix during transition
```

4. **Update authorized_keys** on hosts (via deployment).

5. **Commit and deploy**.

## Rules

### Structure

```nix
{
  users = {
    <username> = "<ssh-ed25519-key>";
  };

  hosts = {
    <hostname> = "<ssh-ed25519-key>";
  };

  deploy = {
    <identifier> = "<ssh-ed25519-key>";
  };

  signing = {
    <hostname> = "<nix-store-signing-key>";
  };
}
```

Keep categories separate for clarity.

### Key Format

**Always include a comment**:
```nix
dustin = "ssh-ed25519 AAAAC3... dustin@laptop";
                                  ^^^^^^^^^^^^^^
                                  Helps identify the key
```

**Use descriptive names**:
```nix
// ✅ Good
laptop = "ssh-ed25519 AAAAC3... root@laptop";
ci = "ssh-ed25519 AAAAC3... ci-runner";

// ❌ Bad
key1 = "ssh-ed25519 AAAAC3...";
my-key = "ssh-ed25519 AAAAC3...";
```

### What Goes Here

✅ **DO include**:
- Public SSH keys (users, hosts, deploy, CI)
- Nix signing public keys
- Any public key used in multiple places

❌ **DON'T include**:
- Private keys (obviously)
- API tokens (use agenix)
- Passwords (use agenix)
- Non-SSH keys (e.g., GPG keys - those go elsewhere)

### Importing Pattern

**Always import from root**:
```nix
let
  keys = import ../keys.nix;     // ✅ Relative to current file
  keys = import ../../keys.nix;  // ✅ Adjust depth as needed
in ...
```

**Not from /nix/store path**:
```nix
// ❌ Don't do this
let
  keys = import /home/dustin/config/keys.nix;  // Breaks on other machines
in ...
```

## Pitfalls

### Pitfall 1: Duplicating Keys

```nix
// ❌ Keys duplicated in secrets.nix
// secrets/secrets.nix
let
  laptop = "ssh-ed25519 AAAAC3...";     // Hardcoded
  homelab = "ssh-ed25519 AAAAC3...";    // Hardcoded
in {
  "secret.age".publicKeys = [ laptop homelab ];
}
```

**Fix**: Import from keys.nix

```nix
// ✅ Single source
let
  keys = import ../keys.nix;
in {
  "secret.age".publicKeys = [ keys.hosts.laptop keys.hosts.homelab ];
}
```

### Pitfall 2: Forgetting to Re-encrypt

After changing keys.nix:

```nix
// keys.nix updated (new host added)
{
  hosts = {
    laptop = "...";
    newhost = "...";  // ← Added
  };
}

// But secrets not re-encrypted!
// newhost can't decrypt secrets
```

**Fix**: Always run `agenix -r` after changing keys.nix

```bash
vim keys.nix        # Add/remove key
agenix -r           # Re-encrypt all secrets
git add keys.nix secrets/
git commit -m "..."
```

### Pitfall 3: Key in Wrong Category

```nix
// ❌ Host key in users section
{
  users = {
    dustin = "ssh-ed25519 AAAAC3... dustin@laptop";
    laptop = "ssh-ed25519 AAAAC3... root@laptop";  // ❌ Should be in hosts
  };
}
```

**Fix**: Organize by category

```nix
// ✅
{
  users = {
    dustin = "ssh-ed25519 AAAAC3... dustin@laptop";
  };
  hosts = {
    laptop = "ssh-ed25519 AAAAC3... root@laptop";
  };
}
```

### Pitfall 4: Not Committing keys.nix

```bash
# Added new key to keys.nix
# Re-encrypted secrets
# Committed secrets but not keys.nix

git add secrets/
git commit -m "re-encrypt secrets"  # ❌ Missing keys.nix

# Now secrets are encrypted to a key not in git!
```

**Fix**: Always commit keys.nix with secrets

```bash
git add keys.nix secrets/
git commit -m "feat(newhost): add key and re-encrypt"
```

## Benefits

1. **Single source of truth**: One place to look for all keys
2. **DRY**: Never duplicate key strings
3. **Consistency**: Same key used everywhere (authorized_keys, agenix, deploy)
4. **Easy rotation**: Change once, re-encrypt, deploy
5. **Audit trail**: Git history shows when keys were added/removed

## Summary

**keys.nix** is the single source for all public keys

**Everything else imports** from keys.nix (secrets.nix, specialArgs, modules)

**Always re-encrypt** after changing keys.nix

**Keep organized** by category (users, hosts, deploy, signing)

## Related

- [Pattern: specialArgs Usage](specialargs-usage.md) - How keys.nix is passed to modules
- [ADR-004: Agenix Secrets](../arch/004-agenix-secrets.md) - How keys are used for secret encryption
- [provisioning.md](../provisioning.md) - Adding host keys during provisioning
