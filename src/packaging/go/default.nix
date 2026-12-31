# go packaging: Go toolchain.
#
# Roles turn it on with my.packaging.go.enable = true.
#
# No linters, formatters or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.go;
in
{
  imports = [ ../fullstack ];

  options.my.packaging.go.enable = lib.mkEnableOption "Go toolchain";

  config = lib.mkIf cfg.enable {
    my.packaging.fullstack.enable = true; # databases, frontend

    environment.systemPackages = [
      pkgs.go
      pkgs.gcc # needed by cgo
    ];
  };
}
