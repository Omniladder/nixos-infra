# ruby packaging: Ruby with bundler.
#
# Roles turn it on with my.packaging.ruby.enable = true.
#
# Gems belong to each project, in its Gemfile.
#
# No linters, formatters or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.ruby;
in
{
  imports = [ ../fullstack ];

  options.my.packaging.ruby.enable = lib.mkEnableOption "Ruby with bundler";

  config = lib.mkIf cfg.enable {
    my.packaging.fullstack.enable = true; # databases, frontend

    environment.systemPackages = [
      pkgs.ruby # ruby, gem, bundle, irb
      pkgs.gcc # compiles gems with C code
      pkgs.gnumake
      pkgs.pkg-config
    ];
  };
}
