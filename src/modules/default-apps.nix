# Schema for my.default-apps: which program fills each role. Declares the options only.
# Every value is null until a role or host sets it.
{ lib, ... }:
let
  slot =
    description:
    lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      inherit description;
    };
in
{
  options.my.default-apps = {
    browser = slot "Default web browser.";
    terminal = slot "Default terminal.";
    fileExplorer = slot "Default file explorer.";
    editor = slot "Default editor.";
    browser2 = slot "Backup web browser.";
    terminal2 = slot "Backup terminal.";
    fileExplorer2 = slot "Backup file explorer.";
    editor2 = slot "Backup editor.";
    appLauncher = slot "Default app launcher (opened to find and start programs).";
    screenLock = slot "Command that locks the screen.";
    powerMenu = slot "Command that opens the power menu (lock, logout, suspend, reboot, shutdown).";
    clipboardHistory = slot "Command that opens the clipboard history menu.";
    notificationCenter = slot "Command that opens or closes the notification center (history panel).";
    notificationStatus = slot "Command that prints notification status as Waybar JSON, one line per change (e.g. swaync-client -swb).";
  }
  // lib.genAttrs (map (n: "default${toString n}") (lib.range 0 9)) (
    _: slot "Secondary default slot."
  );
}
