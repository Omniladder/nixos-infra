# catp-eww: the helper behind the eww "CatP" panel. Every poll and button in
# eww/widgets/windowOne.yuck calls one subcommand here.
#
# Polls print one line and exit 0 even when a value is unavailable ("N/A"), so
# eww does not log an error on every interval. Setters and power actions exit
# non-zero on failure.
#
# The runtime tools (coreutils, curl, jq, wireplumber, brightnessctl, swaylock,
# systemd) are added by writeShellApplication in default.nix, so this script does
# not depend on what else the host has installed.

state_dir="${XDG_RUNTIME_DIR:-/tmp}"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/catp-eww"
location_file="$cache_dir/location"
location_ttl=$((12 * 60 * 60))

die() {
  echo "catp-eww: $*" >&2
  exit 1
}

# ----------------------------
# Battery (sysfs; no upower needed)
# ----------------------------

battery() {
  local bat cap
  for bat in /sys/class/power_supply/BAT*; do
    [ -r "$bat/capacity" ] || continue
    read -r cap < "$bat/capacity" || continue
    echo "Battery: ${cap}%"
    return 0
  done
  echo "Battery: N/A"
}

# ----------------------------
# CPU, RAM, disk, uptime
# ----------------------------

# CPU usage is the change between two samples of /proc/stat, so the value
# from the previous call is kept in the runtime directory. The first call
# after login reports 0%.
cpu() {
  local user nice system idle iowait irq softirq steal
  local idle_now total_now prev_idle=0 prev_total=0 dtotal didle usage=0
  local cache="$state_dir/catp-eww-cpu"

  if ! read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat; then
    echo "CPU: N/A"
    return 0
  fi

  idle_now=$((idle + iowait))
  total_now=$((user + nice + system + idle + iowait + irq + softirq + steal))

  if [ -r "$cache" ]; then
    read -r prev_idle prev_total < "$cache" || true
  fi
  printf '%s %s\n' "$idle_now" "$total_now" > "$cache" || true

  dtotal=$((total_now - prev_total))
  didle=$((idle_now - prev_idle))
  if [ "$prev_total" -gt 0 ] && [ "$dtotal" -gt 0 ]; then
    usage=$(( (100 * (dtotal - didle)) / dtotal ))
  fi
  echo "CPU: ${usage}%"
}

ram() {
  local key val total=0 avail=0
  while read -r key val _; do
    case "$key" in
      MemTotal:) total=$val ;;
      MemAvailable:) avail=$val ;;
    esac
  done < /proc/meminfo

  if [ "$total" -eq 0 ]; then
    echo "RAM: N/A"
    return 0
  fi
  awk -v t="$total" -v a="$avail" \
    'BEGIN { printf "RAM: %.1fGB/%.1fGB\n", (t - a) / 1048576, t / 1048576 }'
}

disk() {
  local used size
  if ! read -r used size < <(df -B1 --output=used,size / | tail -n1) || [ -z "$size" ]; then
    echo "Disk: N/A"
    return 0
  fi
  awk -v u="$used" -v s="$size" \
    'BEGIN { printf "Disk: %.0fGB/%.0fGB\n", u / 1073741824, s / 1073741824 }'
}

uptime_text() {
  local secs
  if ! read -r secs _ < /proc/uptime; then
    echo "Uptime: N/A"
    return 0
  fi
  secs=${secs%.*}
  echo "Uptime: $((secs / 86400))d $(((secs % 86400) / 3600))h $(((secs % 3600) / 60))m"
}

# ----------------------------
# Network: live throughput from /proc/net/dev (every interface except lo).
# This only reads counters; it generates no traffic of its own.
# ----------------------------

# usage: net_rate rx|tx "Label:"
net_rate() {
  local dir="$1" label="$2" column cache cur now prev_bytes prev_time
  case "$dir" in
    rx) column=2 ;;   # received bytes
    tx) column=10 ;;  # transmitted bytes
    *) die "net_rate: bad direction '$dir'" ;;
  esac
  cache="$state_dir/catp-eww-net-$dir"

  # The colon after each interface name is changed to a space so the fields line up.
  cur=$(sed 's/:/ /' /proc/net/dev | awk -v c="$column" 'NR > 2 && $1 != "lo" { s += $c } END { print s + 0 }')
  now=$(date +%s)
  if [ ! -r "$cache" ] || ! read -r prev_bytes prev_time < "$cache"; then
    prev_bytes=$cur
    prev_time=$now
  fi
  printf '%s %s\n' "$cur" "$now" > "$cache" || true

  awk -v label="$label" -v cur="$cur" -v prev="$prev_bytes" -v dt="$((now - prev_time))" '
    BEGIN {
      rate = (dt > 0 && cur >= prev) ? (cur - prev) / dt : 0
      if (rate >= 1048576) printf "%s %.1fMB/s\n", label, rate / 1048576
      else printf "%s %.0fKB/s\n", label, rate / 1024
    }'
}

# ----------------------------
# Location, weather, sunrise and sunset (open-meteo; location from ipinfo)
# ----------------------------

# Prints "lat lon". Uses the cached location for 12 hours, and falls back to
# an old cached value when offline rather than failing.
location() {
  local now mtime=0 loc lat lon
  now=$(date +%s)
  if [ -r "$location_file" ]; then
    mtime=$(stat -c %Y "$location_file") || mtime=0
    if [ $((now - mtime)) -lt "$location_ttl" ]; then
      if read -r lat lon < "$location_file"; then
        echo "$lat $lon"
        return 0
      fi
    fi
  fi

  if loc=$(curl -fsS --max-time 10 https://ipinfo.io/loc) && [[ $loc =~ ^(-?[0-9.]+),(-?[0-9.]+)$ ]]; then
    lat=${BASH_REMATCH[1]}
    lon=${BASH_REMATCH[2]}
    mkdir -p "$cache_dir"
    printf '%s %s\n' "$lat" "$lon" > "$location_file"
    echo "$lat $lon"
    return 0
  fi

  if [ -r "$location_file" ] && read -r lat lon < "$location_file"; then
    echo "$lat $lon"
    return 0
  fi
  return 1
}

weather() {
  local lat lon json temp code desc
  if ! read -r lat lon < <(location); then
    echo "N/A"
    return 0
  fi
  if ! json=$(curl -fsS --max-time 10 "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code&temperature_unit=fahrenheit"); then
    echo "N/A"
    return 0
  fi
  temp=$(jq -r '.current.temperature_2m | round' <<< "$json") || temp=""
  code=$(jq -r '.current.weather_code' <<< "$json") || code=""
  if ! [[ $temp =~ ^-?[0-9]+$ && $code =~ ^[0-9]+$ ]]; then
    echo "N/A"
    return 0
  fi

  case "$code" in
    0) desc="Clear" ;;
    1|2) desc="Partly Cloudy" ;;
    3) desc="Cloudy" ;;
    45|48) desc="Fog" ;;
    51|53|55) desc="Drizzle" ;;
    56|57) desc="Freezing Drizzle" ;;
    61|63|65) desc="Rain" ;;
    66|67) desc="Freezing Rain" ;;
    71|73|75) desc="Snow" ;;
    77) desc="Snow Grains" ;;
    80|81|82) desc="Rain Showers" ;;
    85|86) desc="Snow Showers" ;;
    95) desc="Thunderstorm" ;;
    96|99) desc="Thunderstorm + Hail" ;;
    *) desc="Unknown" ;;
  esac
  echo "$desc ${temp}°F"
}

# usage: sun sunrise|sunset. Prints HH:MM in local time.
sun() {
  local lat lon json t
  if ! read -r lat lon < <(location); then
    echo "N/A"
    return 0
  fi
  if ! json=$(curl -fsS --max-time 10 "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&daily=sunrise,sunset&timezone=auto"); then
    echo "N/A"
    return 0
  fi
  # "2026-02-10T07:01" -> "07:01"
  t=$(jq -r --arg k "$1" '.daily[$k][0] | split("T") | .[1]' <<< "$json") || t=""
  if [[ $t =~ ^[0-9]{2}:[0-9]{2}$ ]]; then
    echo "$t"
  else
    echo "N/A"
  fi
}

# ----------------------------
# Brightness and volume (read)
# ----------------------------

brightness_get() {
  local dir cur max
  for dir in /sys/class/backlight/*; do
    if [ ! -r "$dir/brightness" ] || [ ! -r "$dir/max_brightness" ]; then
      continue
    fi
    read -r cur < "$dir/brightness" || continue
    read -r max < "$dir/max_brightness" || continue
    if [ "$max" -gt 0 ]; then
      echo $((cur * 100 / max))
      return 0
    fi
  done
  echo 0
}

volume_get() {
  local out
  if ! out=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null); then
    echo 0
    return 0
  fi
  # "Volume: 0.45 [MUTED]" -> 45
  awk '{ printf "%.0f\n", $2 * 100 }' <<< "$out"
}

# ----------------------------
# Brightness and volume (set)
# ----------------------------

# Accepts a number from the slider (possibly with decimals) and prints an
# integer from 0 to 100.
percent() {
  [[ $1 =~ ^[0-9]+(\.[0-9]+)?$ ]] || return 1
  awk -v v="$1" 'BEGIN { x = int(v + 0.5); if (x > 100) x = 100; print x }'
}

set_brightness() {
  local pct
  pct=$(percent "${1:-}") || die "bad brightness value: ${1:-}"
  brightnessctl set "${pct}%" > /dev/null || die "brightnessctl failed"
}

set_volume() {
  local pct
  pct=$(percent "${1:-}") || die "bad volume value: ${1:-}"
  # Unmute too, so that moving the slider is always audible.
  wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 || die "wpctl set-mute failed"
  wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ "${pct}%" || die "wpctl set-volume failed"
}

# ----------------------------
# Dispatch
# ----------------------------

case "${1:-}" in
  time) date +%H:%M:%S ;;
  date) date '+%A, %B %d' ;;
  battery) battery ;;
  cpu) cpu ;;
  ram) ram ;;
  disk) disk ;;
  uptime) uptime_text ;;
  net-down) net_rate rx "Down: ↓" ;;
  net-up) net_rate tx "Up: ↑" ;;
  weather) weather ;;
  sunrise) sun sunrise ;;
  sunset) sun sunset ;;
  brightness) brightness_get ;;
  volume) volume_get ;;
  set-brightness) set_brightness "${2:-}" ;;
  set-volume) set_volume "${2:-}" ;;
  lock)
    # Uses swaylock only if it is already installed; otherwise do nothing.
    if command -v swaylock > /dev/null 2>&1; then
      exec swaylock -f
    fi
    ;;
  logout) loginctl kill-user "$(id -un)" ;;
  reboot) systemctl reboot ;;
  shutdown) systemctl poweroff ;;
  suspend) systemctl suspend ;;
  *) die "unknown command: ${1:-}" ;;
esac
