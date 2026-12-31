# csharp packaging: .NET SDK for C#.
#
# Roles turn it on with my.packaging.csharp.enable = true.
#
# No linters, formatters or language servers here, on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.packaging.csharp;
in
{
  imports = [ ../fullstack ];

  options.my.packaging.csharp.enable = lib.mkEnableOption ".NET SDK for C#";

  config = lib.mkIf cfg.enable {
    my.packaging.fullstack.enable = true; # databases, frontend

    # Lets built programs find the .NET runtime, which is not in /usr on NixOS.
    environment.variables.DOTNET_ROOT = "${pkgs.dotnet-sdk_10}/share/dotnet";

    environment.systemPackages = [
      pkgs.dotnet-sdk_10 # dotnet: build, run, test, NuGet
    ];
  };
}
