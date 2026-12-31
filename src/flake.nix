{
  description = "NixOS infrastructure configuration for personal computing fleet";

  inputs = {
    # nixpkgs: the package set and NixOS module system that every host is built from.
    # Tracks nixos-unstable. Other inputs follow this one so the whole fleet
    # shares a single copy of nixpkgs.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # flake-parts: a small helper that splits flake outputs into modules, which is
    # what lets flake-parts/*.nix each contribute to outputs (checks, devShell, hosts).
    # Uses nixpkgs' lib so only one nixpkgs lib is evaluated.
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    # home-manager: declarative per-user config (dotfiles, user packages, user
    # services) as NixOS modules. master tracks nixpkgs-unstable, matching
    # the nixpkgs input above.
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # agenix: encrypts secrets in the repo as .age files, encrypted to the SSH keys
    # of the hosts and users that need them. They are decrypted at activation time
    # to /run/agenix/, so plaintext never enters the Nix store.
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # deploy-rs: builds a host's system closure and pushes it over SSH to a running
    # machine, activating it. Its magic rollback reverts a deploy if the host can't
    # confirm it is still reachable, which is the safety net for remote deploys.
    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # disko: declares disk partitions, LUKS and filesystems in Nix, so a reinstall
    # reproduces the same layout (hosts/vivobook/disk-vivobook.nix).
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # nixos-facter-modules: provides the facter.reportPath option that reads
    # a host's facter.json (hardware scan) to set kernel modules and firmware.
    # nixpkgs itself has no facter.reportPath option, so this input is required.
    nixos-facter-modules = {
      url = "github:numtide/nixos-facter-modules";
    };

    # claude-code-nix: packages Claude Code as a native binary instead of via
    # nixpkgs. Its own bot polls Anthropic's release channel hourly, so a new
    # Claude Code release reaches this input (and DISABLE_AUTOUPDATER=1 is set in
    # the wrapper, since the built-in self-updater can't write to the Nix store
    # anyway) well before nixpkgs' update bot would pick it up. Used by
    # features/claude-code.
    claude-code = {
      url = "github:sadjow/claude-code-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # nix-index-database: a ready-made list of which nixpkgs package has which program, rebuilt
    # weekly. comma (", cowsay hi") needs it to find programs; nixpkgs has comma but not the list,
    # and building it locally would be a slow manual step. Used by roles/laptop-station.
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ self, flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      # Import flake-parts modules from flake-parts/
      imports = [
        ./flake-parts/devshell.nix
        ./flake-parts/language-shells.nix
        ./flake-parts/formatter.nix
        ./flake-parts/checks.nix
        ./flake-parts/machines.nix
      ];

      # Support x86_64-linux (primary) and aarch64-linux (edge cases)
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      # Per-system outputs (packages, devShell, etc.)
      perSystem =
        {
          config,
          self',
          inputs',
          pkgs,
          system,
          ...
        }:
        {
          # Development shell with essential tools
          _module.args.pkgs = import inputs.nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
        };
    };
}
