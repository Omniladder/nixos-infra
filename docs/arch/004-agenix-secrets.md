# ADR-004: Agenix for Secrets Management

**Status**: Accepted

**Date**: 2026-11-12

## Context

A NixOS infrastructure needs to manage secrets:
- Database passwords
- API keys
- SSH private keys for services
- Encryption keys
- OAuth client secrets

Requirements:
- **Declarative**: Secrets in git (encrypted)
- **Secure**: Can't expose plaintext in Nix store or public repo
- **Per-host**: Only authorized hosts can decrypt specific secrets
- **Simple**: Minimal operational overhead

Options for NixOS secrets management:
- sops-nix (Mozilla SOPS)
- agenix (age encryption)
- NixOps keys (deprecated)
- Manual (copy files via SSH)

## Decision

Use **agenix** for all secrets management.

### How It Works

1. **Secrets are encrypted** with age to host SSH public keys
2. **Stored in git** as `.age` files
3. **Decrypted at activation time** to `/run/agenix/<name>`
4. **Services read from `/run/agenix/<name>`** (tmpfs, never persisted)

### Example

**Encrypt a secret**:
```bash
agenix -e database-password.age
# Editor opens, type password, save
```

**Map secret to hosts** (`secrets/secrets.nix`):
```nix
let
  laptop = "ssh-ed25519 AAAAC3...";
  homelab = "ssh-ed25519 AAAAC3...";
in {
  "database-password.age".publicKeys = [ homelab ];
}
```

**Use in config**:
```nix
age.secrets.database-password = {
  file = ../../secrets/database-password.age;
  owner = "postgres";
  mode = "0400";
};

services.postgresql.passwordFile = config.age.secrets.database-password.path;
# Points to /run/agenix/database-password
```

## Options Considered

### Option A: sops-nix (Mozilla SOPS)

**Pros**:
- Widely used (not just in NixOS)
- Supports multiple backends (age, GPG, AWS KMS, GCP KMS, Azure Key Vault)
- Can encrypt partial files (YAML with some fields encrypted)
- Good audit trail (who can decrypt what)

**Cons**:
- More complex (multiple backends to understand)
- YAML-based (not Nix-native)
- Larger dependency (depends on SOPS binary)
- Overkill for a personal infrastructure (KMS not needed)

**Verdict**: Too complex for this use case.

### Option B: agenix (chosen)

**Pros**:
- Simple: just age encryption + Nix module
- Nix-native: secrets map to hosts in Nix code
- Small: single binary (age) + Nix module
- SSH key reuse: Uses existing SSH host keys (no separate key management)
- Widely adopted in NixOS community

**Cons**:
- Full-file encryption only (can't encrypt individual fields in a file)
- Requires SSH keys (but every NixOS host has them anyway)
- No cloud KMS integration (but not needed for personal infra)

**Verdict**: Best balance of simplicity and functionality.

### Option C: Manual Secret Management

Copy secrets via `scp` or `rsync` to hosts.

**Pros**:
- No dependencies
- Maximum control

**Cons**:
- Not declarative (secrets not in git)
- Manual process (error-prone)
- No version control for secrets
- Hard to audit who has access to what
- Doesn't scale (5 hosts × 10 secrets = 50 manual operations)

**Verdict**: Rejected. Not declarative, doesn't scale.

### Option D: Secrets in Nix Store (DON'T DO THIS)

```nix
services.example.password = "hunter2";  # BAD!
```

**Pros**:
- Simple (no encryption needed)

**Cons**:
- **INSECURE**: Nix store is world-readable
- **INSECURE**: Derivations are in binary cache (publicly accessible)
- **INSECURE**: Anyone with read access to `/nix/store` can see secrets

**Verdict**: Absolutely not. This is a security vulnerability.

## Rationale

### Why agenix over sops-nix?

1. **Simpler**: age encryption is straightforward. SOPS with multiple backends is overkill.

2. **Nix-native**: `secrets/secrets.nix` is Nix code. Easy to understand, no YAML.

3. **SSH key reuse**: Every host already has SSH keys. No need for separate age keys or GPG keys.

4. **Smaller dependency**: age is one static binary. SOPS is larger and has more moving parts.

5. **Community adoption**: Both are widely used, but agenix is simpler for small-scale deployments.

### Why encrypted secrets in git?

1. **Declarative**: Everything in git, including secrets (encrypted).

2. **Version control**: Track changes to secrets, revert if needed.

3. **Disaster recovery**: Clone repo, have all secrets (encrypted). Just need host keys or offline age key to decrypt.

4. **Audit trail**: Git history shows when secrets were changed and by whom.

### Why `/run/agenix` (tmpfs)?

1. **Ephemeral**: Secrets exist only in RAM, never written to disk.

2. **Automatic cleanup**: Secrets disappear on reboot.

3. **Least privilege**: Services read from `/run/agenix/<name>`, can't access other secrets.

## Consequences

### Positive

- **Declarative secrets**: Everything in git (encrypted)
- **Simple workflow**: `agenix -e secret.age`, add to `secrets.nix`, commit
- **Secure**: Encrypted at rest, decrypted to tmpfs
- **Per-host access control**: Only hosts with keys in `publicKeys` can decrypt
- **Public repo safe**: Can make the repo public, secrets are encrypted

### Negative

- **Key management**: Must manage SSH host keys (but this is already required for NixOS)
- **Provisioning step**: New hosts need their SSH key added to `secrets.nix` and re-encrypted
- **Offline backup needed**: If you lose host keys and offline age key, secrets are lost forever
- **No partial encryption**: Can't encrypt individual fields (must be full files)

### Mitigation

- **Offline backup**: Keep offline backup of age key and critical secrets on USB stick or paper
- **Key rotation**: Periodically rotate secrets (e.g., annually)
- **Automated re-encryption**: Script to re-encrypt all secrets after adding a host
- **Documentation**: Document secret provisioning in provisioning.md

## Security Considerations

### Threat Model

**Trusted**:
- This repository (after code review)
- Host SSH private keys (on each host only)
- Offline age key (USB stick or paper, kept secure)

**Untrusted**:
- GitHub (could host malicious code if compromised, but can't decrypt secrets)
- Binary cache (could serve malicious builds, mitigated by signature verification)
- Local filesystem on hosts (secrets in `/run/agenix` are protected by file permissions)

### Attack Scenarios

**Attacker compromises GitHub/Forgejo**:
- Can see encrypted secrets (`.age` files)
- Cannot decrypt without host SSH keys
- **Mitigation**: Secrets are safe (encrypted)

**Attacker gets read access to host filesystem**:
- Can read `/run/agenix/<name>` if they have same UID as service
- Cannot read other hosts' secrets
- **Mitigation**: Least privilege (secrets are `0400`, owned by service user)

**Attacker gets root on a host**:
- Can read all secrets on that host
- Cannot read secrets for other hosts (no private key)
- **Mitigation**: Limit root access, monitor for unauthorized access

**Host is lost or stolen**:
- Attacker has the host's SSH private key
- Can decrypt secrets encrypted to that host
- **Mitigation**: Rotate all secrets, re-encrypt without that host's key

**All hosts are lost**:
- If offline age key is also lost, secrets are unrecoverable
- **Mitigation**: Keep offline age key backup in a secure location (safe, safety deposit box)

## Provisioning Workflow

### Adding a New Host

1. **Generate SSH host key** during provisioning (nixos-anywhere does this)
2. **Copy public key** to laptop
3. **Add to `secrets/secrets.nix`**:
   ```nix
   let
     newhost = "ssh-ed25519 AAAAC3...";
   in {
     "secret.age".publicKeys = [ homelab laptop newhost ];
   }
   ```
4. **Re-encrypt secrets**: `agenix -r`
5. **Commit and deploy**

### Rotating a Secret

1. **Generate new secret** (password, API key, etc.)
2. **Re-encrypt**:
   ```bash
   agenix -e secret.age
   # Replace old value with new value
   ```
3. **Commit and push**
4. **Deploy** (or wait for automatic update)
5. **Verify services using the secret still work**

### Revoking a Host's Access

1. **Remove host key** from `secrets/secrets.nix`
2. **Re-encrypt all secrets**: `agenix -r`
3. **Commit and deploy to other hosts**
4. **Optionally rotate secrets** if the revoked host was compromised

## Examples

### Database Password

```nix
// secrets/secrets.nix
{
  "postgres-password.age".publicKeys = [ homelab ];
}

// modules/hosts/homelab/default.nix
{
  age.secrets.postgres-password = {
    file = ../../secrets/postgres-password.age;
    owner = "postgres";
    mode = "0400";
  };

  services.postgresql = {
    enable = true;
    ensureDatabases = [ "myapp" ];
    authentication = ''
      host myapp myapp 127.0.0.1/32 md5
    '';
  };

  # Password file read by service
  services.myapp.database.passwordFile = config.age.secrets.postgres-password.path;
}
```

### OAuth Client Secret

```nix
{
  age.secrets.oauth-client-secret = {
    file = ../../secrets/oauth-client-secret.age;
    owner = "forgejo";
    mode = "0400";
  };

  services.forgejo.settings.oauth2 = {
    clientSecretFile = config.age.secrets.oauth-client-secret.path;
  };
}
```

## Related Decisions

- ADR-003: Hardware Abstraction (host SSH keys used for secret encryption)
- Depends on agenix (external flake input)

## References

- [agenix repository](https://github.com/ryantm/agenix)
- [age encryption](https://age-encryption.org/)
- [sops-nix](https://github.com/Mic92/sops-nix) (alternative)
- [NixOS options search](https://search.nixos.org/options?query=age.secrets) - agenix module options
