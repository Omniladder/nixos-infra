# flake-parts/

Flake-parts modules that define the flake's outputs: `nixosConfigurations`, `devShells`, `formatter`, and `checks`.

`src/flake.nix` loads each file through its `imports` list. Each file covers one output:

- `devshell.nix`: the development shell for this repo
- `language-shells.nix`: one shell per bundle in `packaging/`, e.g. `nix develop .#py`
- `formatter.nix`: the code formatter (nixfmt)
- `checks.nix`: tests and lints

To add a new output, create a file here and add it to `imports` in `flake.nix`.

These files configure the flake, not the machines. The machines themselves are defined by `roles/`, `hosts/`, and `modules/`.
