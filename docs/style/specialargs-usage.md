# Pattern: specialArgs Usage

**Category**: Convention

**Status**: Active

## Problem

NixOS modules need access to flake inputs and static facts (like public keys, username). Two mechanisms exist:
- `specialArgs` - Available everywhere, including in `imports`
- `_module.args` - Available in module body, NOT in `imports`

Without a clear convention, code becomes inconsistent and breaks when imports need access to values.

## Pattern

**Use `specialArgs` only for:**
1. Flake inputs (`inputs`)
2. Static, public facts (`keys`, `username`)
3. Values needed in `imports` statements

**Use options for:**
- Everything else
- Anything configurable
- Any per-host or per-role values

### What Goes Where

| Type | Mechanism | Example |
|------|-----------|---------|
| Flake inputs | `specialArgs` | `inputs.agenix`, `inputs.home-manager` |
| Public keys | `specialArgs` | `keys = import ./keys.nix` |
| Static facts | `specialArgs` | `username = "dustin"` |
| Secrets | **Never specialArgs** | Use agenix, reference by path |
| Configuration | `options` | `my.feature.enable`, `services.*.port` |
| Hardware facts | `options` | `my.hardware.disk`, `my.hardware.nics` |

### Code Structure

```nix
// modules/flake/nixos.nix
nixosConfigurations.laptop = nixpkgs.lib.nixosSystem {
  system = "x86_64-linux";

  specialArgs = {
    inherit inputs;              # Flake inputs
    keys = import ../../keys.nix;  # Public keys
    username = "dustin";         # Static fact
  };

  modules = [
    ./modules
    ./modules/hosts/laptop
  ];
};
```

### In Modules

```nix
// modules/roles/base.nix
{ inputs, keys, username, ... }: {
  imports = [
    inputs.agenix.nixosModules.default  # ✅ Works: inputs is in specialArgs
    inputs.home-manager.nixosModules.default
  ];

  users.users.${username} = {  # ✅ Works: username in specialArgs
    isNormalUser = true;
    openssh.authorizedKeys.keys = [ keys.deploy.laptop ];  # ✅ Public keys OK
  };

  # ❌ NEVER DO THIS
  # services.example.password = "hunter2";  # Plaintext in Nix store!

  # ✅ DO THIS INSTEAD
  age.secrets.example-password.file = ../../secrets/example-password.age;
  services.example.passwordFile = config.age.secrets.example-password.path;
}
```

### Home Manager Integration

home-manager doesn't automatically inherit `specialArgs`, pass them explicitly:

```nix
{
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;

    extraSpecialArgs = {  # ✅ Pass through
      inherit inputs keys username;
    };

    users.${username} = import ./home;
  };
}
```

## Example

**Bad: Using _module.args**

```nix
// ❌ DON'T
{
  _module.args = {
    inherit inputs;
    keys = import ./keys.nix;
  };

  imports = [
    inputs.agenix.nixosModules.default  # ❌ BREAKS: inputs not available in imports
  ];
}
```

**Good: Using specialArgs**

```nix
// ✅ DO
nixosConfigurations.laptop = nixpkgs.lib.nixosSystem {
  specialArgs = {
    inherit inputs;
    keys = import ./keys.nix;
  };

  modules = [
    ({ inputs, ... }: {
      imports = [
        inputs.agenix.nixosModules.default  # ✅ Works
      ];
    })
  ];
};
```

**Bad: Secrets in specialArgs**

```nix
// ❌ NEVER
specialArgs = {
  dbPassword = "hunter2";  # ❌ World-readable in /nix/store!
};
```

**Good: Secrets via agenix**

```nix
// ✅ DO
{
  age.secrets.db-password = {
    file = ../../secrets/db-password.age;
    owner = "postgres";
  };

  services.postgresql.passwordFile = config.age.secrets.db-password.path;
}
```

## Rules

### ✅ DO Use specialArgs For

1. **Flake inputs**: Always `inherit inputs;`
2. **Public SSH keys**: `keys = import ./keys.nix;` (used by agenix and for authorized_keys)
3. **Constant facts**: `username`, `timezone`, `locale` if truly constant across all hosts
4. **Values needed in imports**: Anything used in an `imports = [ ... ];` statement

### ❌ DON'T Use specialArgs For

1. **Secrets**: Never. Use agenix. Everything in Nix goes to `/nix/store` (world-readable)
2. **Per-host config**: Use options (`my.hardware.*`, `networking.hostName`)
3. **Feature flags**: Use options (`my.feature.enable`)
4. **Mutable values**: Anything that changes per-host or per-role

### Why This Matters

**Security**: Secrets in `specialArgs` → `/nix/store` → world-readable → compromised

**Functionality**: `_module.args` doesn't work in `imports`, breaks when you need it most

**Type safety**: Options have types and validation. specialArgs is just data.

## Pitfalls

### Pitfall 1: Putting Secrets in specialArgs

```nix
// ❌ Security vulnerability
specialArgs = {
  apiKey = "sk-abc123...";  # Now in /nix/store/...-source/flake.nix
};

// Check for yourself:
nix-store --query --references $(nix-instantiate '<nixpkgs>' -A hello) | xargs grep -r "sk-abc123"
```

**Fix**: Use agenix

```nix
age.secrets.api-key.file = ../../secrets/api-key.age;
services.example.apiKeyFile = config.age.secrets.api-key.path;  # /run/agenix/api-key
```

### Pitfall 2: Using _module.args Instead

```nix
// ❌ Breaks in imports
_module.args.inputs = inputs;

imports = [
  inputs.agenix.nixosModules.default  # ERROR: inputs is not defined
];
```

**Fix**: Use `specialArgs`

### Pitfall 3: Forgetting home-manager.extraSpecialArgs

```nix
// ❌ home-manager can't see inputs
{ inputs, keys, ... }: {
  home-manager.users.dustin = { pkgs, ... }: {
    programs.git.extraConfig = {
      # ERROR: inputs not available here
      include.path = "${inputs.some-config}/gitconfig";
    };
  };
}
```

**Fix**: Pass through

```nix
{ inputs, keys, username, ... }: {
  home-manager.extraSpecialArgs = { inherit inputs keys username; };

  home-manager.users.${username} = { inputs, ... }: {
    programs.git.extraConfig = {
      include.path = "${inputs.some-config}/gitconfig";  # ✅ Works
    };
  };
}
```

### Pitfall 4: Too Much in specialArgs

```nix
// ❌ Over-using specialArgs
specialArgs = {
  inherit inputs;
  keys = import ./keys.nix;
  username = "dustin";
  hostname = "laptop";           // ❌ Should be option
  enableGaming = true;           // ❌ Should be option
  diskDevice = "/dev/nvme0n1";   // ❌ Should be option
};
```

**Fix**: Only static, public facts

```nix
specialArgs = {
  inherit inputs;
  keys = import ./keys.nix;
  username = "dustin";  // If truly constant for ALL hosts
};

// Everything else as options
modules = [{
  networking.hostName = "laptop";
  my.gaming.enable = true;
  my.hardware.disk = "/dev/disk/by-id/nvme-...";
}];
```

## Summary

**specialArgs is for**: inputs, public keys, and static facts needed in `imports`

**Everything else**: Use typed options

**Never ever**: Put secrets in specialArgs (or anywhere in Nix code)

This keeps the config secure (secrets encrypted), functional (imports work), and type-safe (options validated).

## Related

- [ADR-004: Agenix Secrets](../arch/004-agenix-secrets.md) - Why and how we handle secrets
- [Pattern: keys.nix Single Source](keys-single-source.md) - How public keys are managed
