# fkeys: the Fn-row actions (volume, mic, brightness, keyboard backlight, media).
# Called by the niri binds in default.nix as: fkeys <action>
# Runtime tools (wpctl, brightnessctl, playerctl) are supplied by writeShellApplication.

case "${1:-}" in
  volume-up)     wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+ ;;
  volume-down)   wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- ;;
  volume-mute)   wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
  mic-mute)      wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle ;;
  brightness-up)   brightnessctl set 5%+ ;;
  brightness-down) brightnessctl set 5%- ;;
  kbd-up)        brightnessctl -d asus::kbd_backlight set +1 ;;
  kbd-down)      brightnessctl -d asus::kbd_backlight set 1- ;;
  media-play)    playerctl play-pause ;;
  media-next)    playerctl next ;;
  media-prev)    playerctl previous ;;
  media-stop)    playekrctl stop ;;
  *) echo "fkeys: unknown action '${1:-}'" >&2; exit 2 ;;
esac
