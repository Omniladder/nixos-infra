# java packaging: Java JDK and build tools.
#
# Roles turn it on with my.packaging.java.enable = true.
#
# No linters, formatters or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.java;
in
{
  imports = [ ../fullstack ];

  options.my.packaging.java.enable = lib.mkEnableOption "Java JDK and build tools";

  config = lib.mkIf cfg.enable {
    my.packaging.fullstack.enable = true; # databases, frontend

    # Installs the JDK and sets JAVA_HOME.
    programs.java.enable = true;

    environment.systemPackages = [
      pkgs.maven
      pkgs.gradle
    ];
  };
}
