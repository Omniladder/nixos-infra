{ inputs, ... }: {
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
      devShells.default = pkgs.mkShell {
        name = "nixos-config";

        buildInputs = with pkgs; [
          # Nix tools
          nixfmt
          nix-tree
          nix-diff

          # Deployment tools
          inputs.deploy-rs.packages.${system}.default
          inputs.agenix.packages.${system}.default

          # Git and utilities
          git
          gnumake

          # System tools
          htop
          curl
        ];

        shellHook = ''
          echo "NixOS infrastructure development environment"
          echo "Available commands:"
          echo "  nix flake check     - Run all tests and checks"
          echo "  nix flake update    - Update flake.lock"
          echo "  nix fmt             - Format all Nix files"
          echo "  agenix -e <secret>  - Edit encrypted secret"
          echo ""
        '';
      };
    };
}
