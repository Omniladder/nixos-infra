# Schema for my.default-apps: which program fills each role. Declares the options only.
# Every value is null until a role or host sets it.
{ lib, ... }:
let
  slot = description: lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    inherit description;
  };
in {
  options.my.default-apps = {
    browser = slot "Default web browser.";
    terminal = slot "Default terminal.";
    fileExplorer = slot "Default file explorer.";
    editor = slot "Default editor.";
    appLauncher = slot "Default app launcher (opened to find and start programs).";

    # Fallbacks: used when the default above is not available.
    secondary = {
      browser = slot "Secondary web browser.";
      terminal = slot "Secondary terminal.";
      fileExplorer = slot "Secondary file explorer.";
      editor = slot "Secondary editor.";
    };
  } // lib.genAttrs (map (n: "default${toString n}") (lib.range 0 9))
    (_: slot "Secondary default slot.");
}
