# packaging/

Bundles of tools for one kind of work. Each folder installs a set of programs that are used
together, switched on with one option. For example, `py` is Python plus uv.

Every language bundle also turns on `packaging/fullstack`: SQL
databases, node for a frontend, and API tools. Add shared tools there, not in each bundle.

| Directory | What it holds |
|-----------|---------------|
| `packaging/` | Many packages for one kind of work |
| `features/` | One package plus the config and system settings it needs |
| `modules/` | Shared, reusable setup, like functions in code |
| `roles/` | What a system is: which packaging, features and modules it uses |
| `hosts/` | The hardware of one machine |

## Dev shells

Every folder here is also a dev shell, so a bundle can be used without installing it:

```bash
nix develop ~/nixos-infra/src#py          # from any project folder
nix develop ~/nixos-infra/src#py -c zsh   # same, but in zsh instead of bash
```

With the `direnv` feature (the laptop role has it), run `use-<name>` once in a project folder, e.g.
`use-py`. It writes an `.envrc`, and from then on the shell loads when you `cd` in.

A shell has the bundle's packages and environment variables, not its system settings. Containers
come from the `podman` feature on the machine, and Python's prebuilt wheels need nix-ld; the
laptop role has both. `flake-parts/language-shells.nix` makes the shells.

## Adding one

1. Create `packaging/<name>/default.nix` with the option `my.packaging.<name>.enable`
   (copy `go/` as a start).
2. Import it in the role and set `my.packaging.<name>.enable = true;`.
3. `git add` the folder. Flakes ignore files git does not know about.
   The dev shell appears by itself; step 2 is only for installing the bundle on a machine.

Two bundles may list the same package (`pkgs.nodejs`, say); it is installed once. Do not list
different versions of it, because their programs would clash. A package that needs its own
config belongs in `features/`.
