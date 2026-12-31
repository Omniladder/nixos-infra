# js packaging: JavaScript runtime and package managers.
#
# Roles turn it on with my.packaging.js.enable = true.
#
# No linters, formatters or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.js;
in
{
  imports = [ ../fullstack ];

  options.my.packaging.js.enable = lib.mkEnableOption "JavaScript runtime and package managers";

  config = lib.mkIf cfg.enable {
    my.packaging.fullstack.enable = true; # databases, frontend

    environment.systemPackages = [
      pkgs.nodejs # node, npm, npx
      pkgs.pnpm
    ];
  };
}
