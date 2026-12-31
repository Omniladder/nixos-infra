# lua packaging: Lua and luarocks.
#
# Roles turn it on with my.packaging.lua.enable = true.
#
# luarocks must match the Lua version, so both are 5.4. Install rocks with `luarocks --local`.
#
# No linters, formatters or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.lua;
in
{
  imports = [ ../fullstack ];

  options.my.packaging.lua.enable = lib.mkEnableOption "Lua and luarocks";

  config = lib.mkIf cfg.enable {
    my.packaging.fullstack.enable = true; # databases, frontend

    environment.systemPackages = [
      pkgs.lua5_4
      pkgs.lua54Packages.luarocks
      pkgs.gcc # compiles rocks with C code
    ];
  };
}
