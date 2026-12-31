# cpp packaging: C and C++ compiler and build tools.
#
# Roles turn it on with my.packaging.cpp.enable = true.
#
# One bundle for both languages: gcc compiles C and g++ (same package) compiles C++.
#
# No linters, formatters or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.cpp;
in
{
  imports = [ ../fullstack ];

  options.my.packaging.cpp.enable = lib.mkEnableOption "C and C++ compiler and build tools";

  config = lib.mkIf cfg.enable {
    my.packaging.fullstack.enable = true; # databases, frontend

    environment.systemPackages = [
      pkgs.gcc # gcc, g++
      pkgs.gnumake
      pkgs.cmake
      pkgs.ninja
      pkgs.pkg-config
      pkgs.gdb # debugger
    ];
  };
}
