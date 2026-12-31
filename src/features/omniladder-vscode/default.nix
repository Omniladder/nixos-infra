# omniladder-vscode feature: vscode, the editor (VS Code; unfree, so allowUnfree is set here) from my.default-apps.
# Turns on when "omniladder-vscode" is in my.features.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  enabled = lib.elem "omniladder-vscode" config.my.features;
in
{
  config = lib.mkIf enabled {
    nixpkgs.config.allowUnfree = true;
    environment.systemPackages = [ pkgs.vscode ];
  };
}
