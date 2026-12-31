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
      # nixfmt, wrapped so `nix fmt` with no arguments formats every .nix file in the repo.
      # checks.nix runs the same formatter, so the check and `nix fmt` always agree.
      formatter = pkgs.nixfmt-tree;
    };
}
