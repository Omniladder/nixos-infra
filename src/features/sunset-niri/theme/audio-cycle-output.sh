#!/usr/bin/env bash
# Cycles the system's default audio output to the next output that is
# physically connected right now (built-in speakers/headphone jack,
# HDMI/DisplayPort, USB, Bluetooth), wrapping back to the start. Moves any
# audio that's already playing along with it, and shows a notification.
#
# Everything is discovered fresh from PipeWire on every run -- nothing here
# is specific to one machine's card names, sink names, or profile numbers.
#
# Built-in ("pci" bus) sound chips can usually only run one profile at a
# time, so their physical outputs show up as PipeWire "routes" rather than
# always-on sinks; we pick the best available profile per route (preferring
# one that keeps the mic alive, and stereo over surround) and switch to it
# when that route is chosen. USB and Bluetooth outputs already have their
# own persistent sink while connected, so those are just selected directly.
set -euo pipefail

# Needs the system PipeWire/WirePlumber tools. Say so clearly instead of failing mid-switch.
for tool in pw-dump wpctl; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "audio-cycle-output: $tool not found (is PipeWire/WirePlumber enabled?)" >&2
    exit 1
  fi
done

dump="$(pw-dump)"

# The jq program below turns the raw PipeWire object graph into the next
# "stop" to switch to. It returns {"action":"none"} when there's nothing to
# do (0 or 1 outputs), or {"action":"switch", "kind": "route"|"sink", ...}.
next=$(jq -c '
  def score($p):
    (if ($p.name | contains("+input:")) then 2 else 0 end)
    + (if ($p.name | contains("surround")) then 0 else 1 end);

  . as $all
  # Built-in chips: identified by bus "pci", managed via route/profile switching.
  | [ $all[] | select(.type=="PipeWire:Interface:Device" and .info.props."device.bus"=="pci") ] as $routed
  | ($routed | map(.id)) as $routedIds
  # One stop per currently-available physical output route on those chips.
  | [
      $routed[] as $dev
      | ($dev.info.params.EnumProfile // []) as $profiles
      | ($dev.info.params.EnumRoute // []) as $routes
      | $routes[]
      | select(.direction=="Output" and .available != "no") as $route
      | ( [ $profiles[] | select(.available=="yes" and ((.index) as $i | $route.profiles | index($i) != null)) ] ) as $yes
      # Ports PipeWire can not sense (e.g. fixed internal speakers) report "unknown"; fall back to those.
      | ( if ($yes|length) > 0 then $yes
          else [ $profiles[] | select(.available=="unknown" and ((.index) as $i | $route.profiles | index($i) != null)) ]
          end ) as $candidates
      | select(($candidates|length) > 0)
      | (reduce $candidates[] as $c (null; if . == null or score($c) > score(.) then $c else . end)) as $best
      | { kind: "route", device: $dev.id, profile: $best.index, routeProfiles: $route.profiles,
          label: $route.description, sortkey: [$dev.id, $route.index] }
    ] as $routeStops
  # Everything else (USB, Bluetooth, ...) already has its own sink: one stop per sink.
  | [
      $all[]
      | select(.type=="PipeWire:Interface:Node" and .info.props."media.class"? == "Audio/Sink")
      | select(((.info.props."device.id") as $d | ($routedIds | index($d))) == null)
      | { kind: "sink", id: .id, name: .info.props."node.name",
          label: (.info.props."node.description" // .info.props."node.name"), sortkey: [999999, .id] }
    ] as $sinkStops
  | ($routeStops + $sinkStops | sort_by(.sortkey)) as $stops
  # Work out which stop (if any) is active right now, from the default sink.
  | ( [ $all[] | select(.type=="PipeWire:Interface:Metadata" and .props."metadata.name"=="default") ][0]
      .metadata[]? | select(.key=="default.audio.sink") | .value.name ) as $defaultSinkName
  | ( [ $all[] | select(.type=="PipeWire:Interface:Node" and .info.props."node.name"==$defaultSinkName) ][0] ) as $defaultNode
  | ($defaultNode.info.props."device.id") as $defaultDeviceId
  | ( if ($defaultDeviceId != null and ($routedIds | index($defaultDeviceId)) != null) then
        ( [ $routed[] | select(.id==$defaultDeviceId) ][0].info.params.Profile[0].index ) as $activeProfile
        | ( [ $stops | to_entries[]
              | select(.value.kind=="route" and .value.device==$defaultDeviceId
                       and (.value.routeProfiles | index($activeProfile) != null)) ][0].key )
      else
        ( $defaultNode | if . == null then null else
            ( [ $stops | to_entries[] | select(.value.kind=="sink" and .value.id==$defaultNode.id) ][0].key )
          end )
      end
    ) as $currentIndex
  | ($stops|length) as $count
  | if $count <= 1 then
      { action: "none" }
    else
      ( $stops[ if $currentIndex == null then 0 else ($currentIndex + 1) % $count end ] ) as $next
      | { action: "switch" } + $next
    end
' <<<"$dump")

action=$(jq -r '.action' <<<"$next")
[ "$action" = "none" ] && exit 0

kind=$(jq -r '.kind' <<<"$next")
# shellcheck disable=SC2034 # used by the notify-send below, currently commented out
label=$(jq -r '.label' <<<"$next")

if [ "$kind" = "route" ]; then
  device=$(jq -r '.device' <<<"$next")
  profile=$(jq -r '.profile' <<<"$next")
  wpctl set-profile "$device" "$profile"

  # Switching profile tears down and recreates the sink node; wait for the
  # one belonging to this device to come back (normally takes well under a second).
  sink_id=""
  for _ in $(seq 1 20); do
    sink_id=$(pw-dump | jq -r --argjson d "$device" \
      '.[] | select(.info.props."device.id"?==$d and .info.props."media.class"?=="Audio/Sink") | .id' | head -n1)
    [ -n "$sink_id" ] && break
    sleep 0.1
  done
  [ -z "$sink_id" ] && exit 1
else
  sink_id=$(jq -r '.id' <<<"$next")
fi

# Re-dump: need this sink's current serial, and every stream that's playing right now.
dump2="$(pw-dump)"
sink_serial=$(jq -r --argjson s "$sink_id" '.[] | select(.id==$s) | .info.props."object.serial"' <<<"$dump2")

wpctl set-default "$sink_id"

# Move any audio that's already playing onto the new output. wpctl set-default
# only affects streams created from now on, so each live stream needs its
# target explicitly retargeted via the session metadata.
jq -r '.[] | select(.info.props."media.class"? == "Stream/Output/Audio") | .id' <<<"$dump2" \
  | while read -r stream_id; do
      pw-metadata -n default "$stream_id" target.object "$sink_serial" >/dev/null
    done

# Notifications are off; would otherwise show which output it switched to.
#notify-send "Audio Output" "$label"

