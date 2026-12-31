# fkeys: the Fn-row keys (volume, mic mute, brightness, keyboard backlight, media)
# on the niri session. The keys arrive as XF86 keysyms; each one runs an action in
# ./fkeys.sh through the fkeys helper. The binds are added to niri through
# my.niri.extraBinds (declared in features/sunset-niri, so that feature must be on too).
#
# Roles turn it on with my.fkeys.enable = true.
#
# Which physical key sends which XF86 keysym is hardware-specific. Check with wev
# on the niri session and adjust the list below if a key does the wrong thing.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.fkeys;

  fkeys = pkgs.writeShellApplication {
    name = "fkeys";
    runtimeInputs = with pkgs; [
      coreutils
      wireplumber # wpctl
      brightnessctl
      playerctl
    ];
    text = builtins.readFile ./fkeys.sh;
  };

  # One bind: the keysym runs "fkeys <action>". allow-when-locked so they work on the lock screen.
  key =
    keysym: action:
    "XF86${keysym} allow-when-locked=true { spawn \"${fkeys}/bin/fkeys\" \"${action}\"; }";

  binds = lib.concatStringsSep "\n    " [
    (key "AudioRaiseVolume" "volume-up")
    (key "AudioLowerVolume" "volume-down")
    (key "AudioMute" "volume-mute")
    (key "AudioMicMute" "mic-mute")
    (key "MonBrightnessUp" "brightness-up")
    (key "MonBrightnessDown" "brightness-down")
    (key "KbdBrightnessUp" "kbd-up")
    (key "KbdBrightnessDown" "kbd-down")
    (key "AudioPlay" "media-play")
    (key "AudioNext" "media-next")
    (key "AudioPrev" "media-prev")
    (key "AudioStop" "media-stop")
  ];
in
{
  options.my.fkeys.enable = lib.mkEnableOption "Fn-row keys (volume, mic, brightness, kbd backlight, media) on niri";

  config = lib.mkIf cfg.enable {
    my.niri.extraBinds = binds;

    # brightnessctl's udev rule hands the backlight and keyboard LEDs to the "video"
    # group (laptop-station adds the user to it).
    services.udev.packages = [ pkgs.brightnessctl ];

    environment.systemPackages = [ fkeys ];
  };
}
