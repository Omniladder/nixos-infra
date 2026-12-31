# fullstack packaging: what an app needs around its backend language: SQL databases, a web
# frontend and API testing. Every language bundle in packaging/ turns it on.
#
# Language bundles turn it on; a role can also set my.packaging.fullstack.enable = true.
#
# This installs programs only. No database server runs in the background; start one per
# project, in a container or with initdb/pg_ctl. Containers are not part of this bundle: they need
# system settings, so a role turns on features/podman itself.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.fullstack;
in
{
  options.my.packaging.fullstack.enable = lib.mkEnableOption "databases and frontend tools";

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      # Databases
      pkgs.postgresql # psql, and initdb/pg_ctl for a per-project server
      pkgs.redis # redis-cli, redis-server
      pkgs.sqlite

      # Frontend
      pkgs.nodejs # node, npm, npx
      pkgs.pnpm
      pkgs.typescript # tsc

      # Working on the app
      pkgs.httpie # call APIs from the terminal
      pkgs.just # project command runner
    ];

    # initdb reads its templates from here; NixOS does not link this directory by default.
    environment.pathsToLink = [ "/share/postgresql" ];

    # Database drivers with C code (Ruby's pg, Rust's pq-sys, ...) ask pkg-config where the
    # libraries are. NixOS has no /usr/lib, so name the common ones here.
    environment.variables.PKG_CONFIG_PATH = lib.concatStringsSep ":" [
      (lib.makeSearchPathOutput "dev" "lib/pkgconfig" [
        pkgs.libpq # PostgreSQL client
        pkgs.sqlite
        pkgs.openssl
        pkgs.libyaml # Ruby's psych, which Rails needs
      ])
      (lib.makeSearchPathOutput "dev" "share/pkgconfig" [ pkgs.zlib ]) # keeps its .pc file in share
    ];
  };
}
