# ADR-001: Flake-Parts and Import-Tree for Repository Structure

**Status**: Accepted

**Date**: 2026-11-12

## Context

A NixOS infrastructure repository needs to organize:
- Multiple host configurations
- Shared roles and features
- Development tooling
- CI/CD definitions
- Package overlays
- Tests and checks

Traditional approaches have problems:
- **Monolithic `flake.nix`**: Everything in one file becomes unmaintainable (500+ lines)
- **Manual imports**: Every new module requires updating an import list, error-prone
- **Flat structure**: No clear organization between concerns

The repository needs to scale from 1 machine to 5+ machines while staying maintainable.

## Decision

Use **flake-parts** for modular flake organization and **import-tree** for automatic module discovery.

### Flake-Parts

Split `flake.nix` into per-concern modules under `modules/flake/`:
- `nixos.nix` - Defines `nixosConfigurations`
- `devshell.nix` - Defines development environment
- `formatter.nix` - Defines code formatter
- `packages.nix` - Defines custom packages
- `checks.nix` - Defines tests and checks

`flake.nix` becomes minimal:
```nix
{
  inputs.flake-parts.url = "github:hercules-ci/flake-parts";
  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } {
    imports = [ ./modules ];
  };
}
```

### Import-Tree

Auto-discover all `.nix` files under `modules/`:
```nix
{ import-tree, ... }:
{
  imports = import-tree.mkImportTree ./. { };
}
```

Every file under `modules/roles/`, `modules/features/`, `modules/hosts/` is automatically imported.

## Options Considered

### Option A: Monolithic flake.nix

**Pros**:
- Simple: everything in one file
- No additional dependencies

**Cons**:
- Unscalable: 500+ lines for 5 hosts
- Hard to navigate
- Merge conflicts when multiple changes
- No separation of concerns

**Verdict**: Rejected. Doesn't scale.

### Option B: Manual imports with lib.mkModule

**Pros**:
- More modular than monolithic
- No extra dependencies beyond nixpkgs

**Cons**:
- Every new module requires updating an import list
- Error-prone: easy to forget to add a module
- Still requires manually organizing flake outputs

**Verdict**: Better than Option A, but still manual work.

### Option C: Flake-parts + import-tree (chosen)

**Pros**:
- Clean separation of concerns (flake vs NixOS modules)
- Zero-maintenance imports (just create a file, it's auto-discovered)
- Easy to navigate (logical directory structure)
- Scales to hundreds of modules
- Proven pattern (used by nix-darwin, others)

**Cons**:
- Two additional dependencies (flake-parts, import-tree)
- Slightly more complex initial setup
- Every `.nix` file must be a valid module (can't have helper files)

**Verdict**: Best balance of maintainability and simplicity.

## Rationale

### Why flake-parts?

1. **Separation of concerns**: Flake outputs (dev shell, packages, checks) are different from NixOS modules (host configs, features). They should be in different files.

2. **Composability**: Each flake module is independent. Adding a new output type is just creating a new file.

3. **Readability**: It's immediately clear where to find things:
   - Want to change dev shell? → `modules/flake/devshell.nix`
   - Want to add a test? → `modules/flake/checks.nix`
   - Want to add a host? → `modules/flake/nixos.nix`

4. **Community adoption**: flake-parts is widely used and well-maintained.

### Why import-tree?

1. **Zero-maintenance imports**: Adding a new feature is just `touch modules/features/my-feature.nix`. No need to update an import list anywhere.

2. **Prevents forgotten imports**: Can't forget to import a module because there's no manual import list.

3. **Encourages modular design**: Since imports are automatic, there's no friction to creating new modules.

4. **Consistent discovery**: Every module is treated the same way.

### Why both together?

flake-parts organizes **flake outputs**. import-tree organizes **NixOS modules**. They solve different problems.

Together, they provide:
- Clear structure (flake outputs separate from NixOS modules)
- Automatic discovery (no manual imports)
- Scalability (works for 5 machines or 50)

## Consequences

### Positive

- **Easy to add new modules**: Create a file, it's auto-discovered
- **Clear organization**: Logical directory structure
- **Reduced merge conflicts**: Changes to different concerns touch different files
- **Scales well**: Tested with hundreds of modules in other projects
- **IDE-friendly**: Navigate by directory structure

### Negative

- **Two additional dependencies**: Adds flake-parts and import-tree to `flake.nix` inputs (but both are small and stable)
- **Learning curve**: Developers must understand flake-parts convention
- **File must be valid modules**: Can't have arbitrary `.nix` helper files (use `.nix.disabled` or move to a subdirectory)
- **Less explicit**: Import list in code acts as documentation; with import-tree, you must explore the directory

### Mitigation

- **Documentation**: Clear docs explaining the structure (ARCHITECTURE.md, CLAUDE.md)
- **README files**: Each `modules/` subdirectory has a README explaining what goes there
- **Consistent patterns**: All features follow the same pattern, easy to copy-paste and modify

## References

- [flake-parts documentation](https://flake.parts/)
- [import-tree repository](https://github.com/nix-community/import-tree)
- [nikitawootten/infra](https://github.com/nikitawootten/infra) - Reference implementation
- [nix-darwin](https://github.com/LnL7/nix-darwin) - Uses similar pattern

## Related Decisions

- ADR-002: Roles and Features Pattern (depends on import-tree for discovery)
