# rust packaging: Rust compiler and cargo.
#
# Roles turn it on with my.packaging.rust.enable = true.
#
# No linters, formatters or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.rust;
in
{
  imports = [ ../fullstack ];

  options.my.packaging.rust.enable = lib.mkEnableOption "Rust compiler and cargo";

  config = lib.mkIf cfg.enable {
    my.packaging.fullstack.enable = true; # databases, frontend

    environment.systemPackages = [
      pkgs.rustc
      pkgs.cargo
      pkgs.gcc # cargo links with it
      pkgs.pkg-config # finds C libraries for -sys crates
    ];
  };
}
