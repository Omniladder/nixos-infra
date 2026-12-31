# ts packaging: TypeScript compiler. Node runs .ts files directly: `node app.ts`.
#
# Roles turn it on with my.packaging.ts.enable = true.
#
# Turns on the js bundle too, for node, pnpm and the full-stack tools.
#
# No linters, formatters or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.ts;
in
{
  imports = [ ../js ];

  options.my.packaging.ts.enable = lib.mkEnableOption "TypeScript compiler";

  config = lib.mkIf cfg.enable {
    my.packaging.js.enable = true;

    environment.systemPackages = [
      pkgs.typescript # tsc
    ];
  };
}
