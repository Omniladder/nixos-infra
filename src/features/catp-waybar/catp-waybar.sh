# catp-waybar: the helper behind the custom modules in the catp-waybar bar.
#
#   catp-waybar output                    prints the focused niri output (e.g. eDP-1)
#   catp-waybar volume [up|down|mute]     prints the volume bar (after an optional change)
#   catp-waybar brightness [up|down]      prints the brightness bar (after an optional change)
#
# Output is one JSON object per line ({"text": ..., "class": ...}) because the Waybar custom
# modules use return-type "json". When a value is unavailable the text is "N/A" and the
# class is "unavailable"; the script still exits 0 so Waybar does not log an error on every poll.
#
# Icons are Nerd Font (Material Design) glyphs and bar cells are box-drawing characters, written
# as \U escapes so the source stays plain ASCII. The runtime tools (wpctl, brightnessctl, jq, awk,
# coreutils) are added by writeShellApplication in default.nix. The output module calls "niri" from
# PATH, which the niri session provides.

# Icon codepoints (Material Design icons in Nerd Font).
volume_off=$'\U000F075F'
volume_low=$'\U000F057F'
volume_medium=$'\U000F0580'
volume_high=$'\U000F057E'
brightness_icon=$'\U000F00E0'
monitor_icon=$'\U000F0379'

# Level bar: filled and empty cells (heavy and light horizontal box-drawing lines).
bar_on=$'\U2501'
bar_off=$'\U2500'
bar_cells=10

json() {
  printf '{"text":"%s","class":"%s"}\n' "$1" "$2"
}

# level_bar PERCENT -> a bar of bar_cells cells, filled in proportion to PERCENT.
level_bar() {
  local pct=$1 filled i out=""
  filled=$(( (pct * bar_cells + 50) / 100 ))
  for ((i = 0; i < bar_cells; i++)); do
    if (( i < filled )); then
      out+=$bar_on
    else
      out+=$bar_off
    fi
  done
  printf '%s' "$out"
}

output() {
  local name
  if ! name=$(niri msg -j focused-output 2>/dev/null | jq -r '.name // empty' 2>/dev/null) || [ -z "$name" ]; then
    json "$monitor_icon N/A" "unavailable"
    return 0
  fi
  json "$monitor_icon $name" ""
}

volume() {
  local out vol icon
  case "${1:-status}" in
    up) wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 2%+ ;;
    down) wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 2%- ;;
    mute) wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
    status) ;;
    *) echo "catp-waybar: unknown volume action: $1" >&2; exit 2 ;;
  esac

  if ! out=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null); then
    json "N/A" "unavailable"
    return 0
  fi

  # wpctl prints "Volume: 0.45" (and " [MUTED]" when muted).
  vol=$(awk '{ printf "%d", $2 * 100 }' <<< "$out")
  if [[ $out == *MUTED* ]]; then
    json "$volume_off $(level_bar "$vol")" "muted"
    return 0
  fi

  if (( vol >= 50 )); then
    icon=$volume_high
  elif (( vol > 0 )); then
    icon=$volume_medium
  else
    icon=$volume_low
  fi
  json "$icon $(level_bar "$vol")" ""
}

brightness() {
  local info pct
  case "${1:-status}" in
    up) brightnessctl -c backlight set 2%+ > /dev/null ;;
    down) brightnessctl -c backlight set 2%- > /dev/null ;;
    status) ;;
    *) echo "catp-waybar: unknown brightness action: $1" >&2; exit 2 ;;
  esac

  # brightnessctl -m prints "device,class,current,percent%,max"; take the percent field.
  if ! info=$(brightnessctl -m -c backlight 2>/dev/null) || [ -z "$info" ]; then
    json "N/A" "unavailable"
    return 0
  fi
  pct=$(awk -F, '{ gsub("%", "", $4); print $4 }' <<< "$info")
  json "$brightness_icon $(level_bar "$pct")" ""
}

case "${1:-}" in
  output) output ;;
  volume) shift; volume "${1:-}" ;;
  brightness) shift; brightness "${1:-}" ;;
  *)
    echo "usage: catp-waybar output | volume [up|down|mute] | brightness [up|down]" >&2
    exit 2
    ;;
esac
