{ inputs, ... }: {
  perSystem = { config, self', inputs', pkgs, system, ... }: {
    formatter = pkgs.nixfmt-rfc-style;
  };
}
